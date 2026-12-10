import AVFoundation

/// Non-speech sound. Units are feet: the listener stands where the avatar is,
/// facing the avatar's heading (up the screen is -z). Works on any stereo headphones. Bluetooth adds ~200 ms of lag,
/// wall contacts also retain their immediate haptic feedback.
final class SpatialAudio {
    /// Every one-shot sound, by name, loudness, and pan (-1 left ear only, 0
    /// both, 1 right only), for the laptop viewer's sound panel.
    var onSound: ((String, Float, Float) -> Void)?
    /// The real left and right output levels (RMS, 0 to 1), measured off the
    /// mixer about 40 times a second, so the viewer shows what each ear gets.
    var onLevels: ((Float, Float) -> Void)?
    private let engine = AVAudioEngine()
    private let environment = AVAudioEnvironmentNode()
    private let effects = AVAudioPlayerNode()
    private let warning = AVAudioPlayerNode()
    private let turn = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    private lazy var warningBuffer = Synth.buffer(format, seconds: 0.12) { _, t in
        let envelope = min(t / 0.008, 1, (0.12 - t) / 0.015)
        return Float(0.22 * envelope * sin(2 * .pi * 2400 * t))
    }

    private lazy var turnTickBuffer = Synth.tick(format)
    private lazy var chimeBuffer = Synth.chime(format, gain: 0.8)
    private lazy var micOn = Synth.cue(format, rising: true)
    private lazy var micOff = Synth.cue(format, rising: false)

    init(frontDoor: CGPoint) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)

        [environment, effects, warning, turn].forEach(engine.attach)
        engine.connect(environment, to: engine.mainMixerNode, format: nil)
        engine.connect(effects, to: engine.mainMixerNode, format: format)
        engine.connect(warning, to: engine.mainMixerNode, format: format)
        engine.connect(turn, to: engine.mainMixerNode, format: format)

        environment.outputType = .headphones
        environment.distanceAttenuationParameters.distanceAttenuationModel = .inverse
        environment.distanceAttenuationParameters.referenceDistance = 6
        environment.distanceAttenuationParameters.maximumDistance = 120
        environment.distanceAttenuationParameters.rolloffFactor = 0.9
        environment.listenerAngularOrientation = AVAudio3DAngularOrientation(yaw: 0, pitch: 0, roll: 0)
        installLevelTap()
        turn.volume = 0.35

        let center = NotificationCenter.default
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine,
                           queue: .main) { [weak self] _ in self?.recover() }
        // Siri, a phone call, or another app can stop the engine.
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil,
                           queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if raw == AVAudioSession.InterruptionType.ended.rawValue { self?.recover() }
        }
        center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil,
                           queue: .main) { [weak self] _ in self?.recover() }
        start()
    }

    /// Playing a node on a stopped engine throws an Objective-C exception, so
    /// every play goes through here.
    @discardableResult
    private func start() -> Bool {
        if engine.isRunning { return true }
        try? AVAudioSession.sharedInstance().setActive(true)
        do { try engine.start() } catch { print("Audio engine failed: \(error)") }
        return engine.isRunning
    }

    /// Headphones plugged in or AirPods connected: the engine stops and drops its schedule.
    private func recover() {
        installLevelTap()
        start()
    }


    func moveListener(to p: CGPoint) {
        environment.listenerPosition = AVAudio3DPoint(x: Float(p.x), y: 0, z: Float(p.y))
    }

    /// Turns the listener to `heading` (radians, 0 = up the screen, clockwise).
    func face(_ heading: Double) {
        environment.listenerVectorOrientation = AVAudio3DVectorOrientation(
            forward: AVAudio3DVector(x: Float(sin(heading)), y: 0, z: Float(-cos(heading))),
            up: AVAudio3DVector(x: 0, y: 1, z: 0))
    }



    /// Measures the mixed output per channel. Listening only: the tap copies the
    /// signal and changes nothing anyone hears.
    private func installLevelTap() {
        let mixer = engine.mainMixerNode
        mixer.removeTap(onBus: 0)
        mixer.installTap(onBus: 0, bufferSize: 1024, format: mixer.outputFormat(forBus: 0)) { [weak self] buffer, _ in
            guard let data = buffer.floatChannelData else { return }
            let n = Int(buffer.frameLength), channels = Int(buffer.format.channelCount)
            guard n > 0 else { return }
            func rms(_ c: Int) -> Float {
                var sum: Float = 0
                for i in 0..<n { sum += data[c][i] * data[c][i] }
                return (sum / Float(n)).squareRoot()
            }
            let left = rms(0), right = channels > 1 ? rms(1) : left
            DispatchQueue.main.async { self?.onLevels?(left, right) }
        }
    }

    /// Short high-pitched warning, independent of narration and other effects.
    func wallWarning() {
        onSound?("Wall warning beep", 1, 0)
        guard start() else { return }
        warning.scheduleBuffer(warningBuffer, at: nil, options: .interrupts)
        warning.play()
    }

    /// A soft tick in one ear only: the side to turn toward. Panned, not
    /// spatial, so it can't be heard as coming from somewhere in the house.
    func turnTick(right: Bool) {
        onSound?(right ? "Turn tick · right" : "Turn tick · left", 0.6, right ? 1 : -1)
        guard start() else { return }
        turn.pan = right ? 1 : -1
        turn.scheduleBuffer(turnTickBuffer, at: nil, options: .interrupts)
        turn.play()
    }

    /// Front door chime, played in the head (not spatial).
    func chime() {
        onSound?("Front door chime", 0.8, 0)
        guard start() else { return }
        effects.scheduleBuffer(chimeBuffer, at: nil, options: .interrupts)
        effects.play()
    }

    /// Two quick notes, rising as the mic opens and falling as it closes.
    func cue(listening on: Bool) {
        onSound?(on ? "Mic on" : "Mic off", 0.5, 0)
        guard start() else { return }
        effects.scheduleBuffer(on ? micOn : micOff, at: nil, options: .interrupts)
        effects.play()
    }
}

/// Every sound is synthesized, so there are no audio assets to manage.
enum Synth {
    static func buffer(_ format: AVAudioFormat, seconds: Double, _ sample: (Int, Double) -> Float) -> AVAudioPCMBuffer {
        let n = AVAudioFrameCount(seconds * format.sampleRate)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n)!
        buf.frameLength = n
        let data = buf.floatChannelData![0]
        for i in 0..<Int(n) { data[i] = sample(i, Double(i) / format.sampleRate) }
        return buf
    }

    static func normalize(_ buf: AVAudioPCMBuffer, peak: Float) -> AVAudioPCMBuffer {
        let data = buf.floatChannelData![0]
        var m: Float = 0.0001
        for i in 0..<Int(buf.frameLength) { m = max(m, abs(data[i])) }
        for i in 0..<Int(buf.frameLength) { data[i] *= peak / m }
        return buf
    }

    static func chime(_ f: AVAudioFormat, gain: Float) -> AVAudioPCMBuffer {
        normalize(buffer(f, seconds: 0.6) { _, t in
            let env = Float(min(t / 0.005, 1) * exp(-t / 0.16))
            return env * Float(sin(2 * .pi * 1046.5 * t) + 0.5 * sin(2 * .pi * 1568 * t))
        }, peak: gain)
    }


    /// A short, low wooden tick, quieter and duller than anything else, so it
    /// can repeat under speech without getting in the way.
    static func tick(_ f: AVAudioFormat) -> AVAudioPCMBuffer {
        normalize(buffer(f, seconds: 0.06) { _, t in
            Float(min(t / 0.002, 1) * exp(-t / 0.012) * sin(2 * .pi * 740 * t))
        }, peak: 0.5)
    }

    /// Two short notes a fifth apart, 0.2 s in all.
    static func cue(_ f: AVAudioFormat, rising: Bool) -> AVAudioPCMBuffer {
        let (first, second) = rising ? (660.0, 990.0) : (990.0, 660.0)
        return normalize(buffer(f, seconds: 0.2) { _, t in
            let hz = t < 0.09 ? first : second
            let u = t < 0.09 ? t : t - 0.09
            return Float(min(u / 0.005, 1) * exp(-u / 0.05) * sin(2 * .pi * hz * u))
        }, peak: 0.5)
    }
}
