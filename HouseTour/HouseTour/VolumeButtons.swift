import AVFoundation
import MediaPlayer
import UIKit

/// Volume button walking. iOS has no direct way to read the volume buttons,
/// so this watches the system volume: each change is a press (see
/// `VolumePresses`), and the volume is set straight back to home through the
/// system volume slider. Having that slider in the app also keeps iOS from
/// showing its volume pop-up.
final class VolumeButtons {
    /// The system volume slider, kept off screen. It must stay in the view
    /// tree and not be hidden or fully transparent, or iOS shows its pop-up
    /// and ignores the slider.
    let volumeView = MPVolumeView(frame: CGRect(x: -100, y: -100, width: 1, height: 1))
    /// A press: true steps forward, false steps back.
    var onPress: ((Bool) -> Void)?
    private(set) var isOn = false

    private var presses: VolumePresses?
    private var observation: NSKeyValueObservation?

    init() {
        volumeView.alpha = 0.01
        volumeView.isUserInteractionEnabled = false
        volumeView.isAccessibilityElement = false
        volumeView.accessibilityElementsHidden = true
    }

    /// Starts reading presses. Returns the volume before walking, which comes
    /// back on `stop()`.
    @discardableResult
    func start() -> Float {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(true)
        let presses = VolumePresses(original: session.outputVolume)
        self.presses = presses
        isOn = true
        if presses.home != presses.original { setVolume(presses.home) }
        observation = session.observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let volume = change.newValue else { return }
            DispatchQueue.main.async { self?.read(volume) }
        }
        return presses.original
    }

    /// Stops reading presses and puts the volume back where it was.
    func stop() {
        guard isOn else { return }
        isOn = false
        observation = nil
        if let presses { setVolume(presses.original) }
        presses = nil
    }

    private func read(_ volume: Float) {
        guard isOn, var presses else { return }
        let forward = presses.reading(volume, at: ProcessInfo.processInfo.systemUptime)
        self.presses = presses
        if let forward { onPress?(forward) }
        // Back to home after every press, even a held repeat that took no step.
        guard presses.isAway(volume) else { return }
        let home = presses.home
        DispatchQueue.main.async { [weak self] in self?.setVolume(home) }
    }

    private func setVolume(_ value: Float) {
        guard let slider = volumeView.subviews.compactMap({ $0 as? UISlider }).first else { return }
        slider.value = value
    }
}
