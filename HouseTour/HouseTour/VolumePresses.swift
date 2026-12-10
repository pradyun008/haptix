import Foundation

/// Turns system volume readings into volume button presses while walking.
/// When walking starts, the volume becomes the home level. A press moves the
/// volume a notch away from home and the app sets it straight back. So every
/// reading is compared with home, not with the last reading: above is a step
/// forward, below a step back, and home itself is the app's own reset.
struct VolumePresses {
    /// One press of a volume button: iPhones have 16 steps.
    static let notch: Float = 1.0 / 16
    /// A held button repeats faster than this; a person pressing again doesn't.
    /// Tune on a device.
    static let holdGap: TimeInterval = 0.2

    /// The volume before walking started, put back when it stops.
    let original: Float
    /// Where the volume sits while walking: at 100% or 0% a press changes
    /// nothing, so home is kept a notch in from either end.
    let home: Float

    private var last: (forward: Bool, time: TimeInterval)?

    init(original: Float) {
        self.original = original
        home = min(max(original, Self.notch), 1 - Self.notch)
    }

    /// true = step forward, false = step back, nil = not a press (the app's
    /// reset back to home, or a held button repeating).
    mutating func reading(_ volume: Float, at time: TimeInterval) -> Bool? {
        guard isAway(volume) else { return nil }
        let forward = volume > home
        defer { last = (forward, time) }
        if let last, last.forward == forward, time - last.time < Self.holdGap { return nil }
        return forward
    }

    /// Whether the volume has to be set back to home. True for every press,
    /// counted or not: a held button's repeats would otherwise creep the
    /// volume to an end, where presses can't be detected.
    func isAway(_ volume: Float) -> Bool {
        abs(volume - home) > 0.001
    }
}
