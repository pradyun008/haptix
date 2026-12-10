import Foundation

// Turning volume readings into steps: the home level, the app's own reset,
// holding a button, and the ends of the volume range.

func check(_ ok: @autoclosure () -> Bool, _ message: @autoclosure () -> String) {
    if !ok() { print("FAIL: " + message()); exit(1) }
}

@main
struct VolumeRegression {
    static func main() {
        // Home keeps a middle volume, and moves one notch in from either end.
        check(VolumePresses(original: 0.5).home == 0.5, "home keeps a middle volume")
        check(VolumePresses(original: 1).home == 0.9375, "home at 100% moves one notch down")
        check(VolumePresses(original: 0).home == 0.0625, "home at 0% moves one notch up")
        check(VolumePresses(original: 0.97).home == 0.9375, "home near the top clamps")

        // A press, then the app setting the volume back to home.
        var v = VolumePresses(original: 0.5)
        check(v.reading(0.5625, at: 0) == true, "up is forward")
        check(v.reading(0.5, at: 0.01) == nil, "reset echo is ignored")
        check(v.reading(0.4375, at: 1) == false, "down is back")

        // Two quick presses before the reset lands are two steps.
        v = VolumePresses(original: 0.5)
        check(v.reading(0.5625, at: 0) == true && v.reading(0.625, at: 0.25) == true, "two quick presses are two steps")

        // Holding a button repeats the change quickly: one step.
        v = VolumePresses(original: 0.5)
        check(v.reading(0.5625, at: 0) == true, "hold: first step")
        check(v.reading(0.5625, at: 0.1) == nil && v.reading(0.5625, at: 0.2) == nil
              && v.reading(0.5625, at: 0.3) == nil, "hold takes one step")
        check(v.reading(0.5625, at: 0.6) == true, "a new press after letting go")

        // A held button's repeats aren't steps, but they still move the volume
        // away from home, so it must be set back each time or a long hold
        // would creep the volume to 100%, where presses up can't be heard.
        v = VolumePresses(original: 0.5)
        check(v.reading(0.5625, at: 0) == true, "hold reset: first step")
        check(v.reading(0.625, at: 0.1) == nil && v.isAway(0.625), "a held repeat still needs setting back")
        check(!v.isAway(0.5), "home needs no setting back")

        // Changing direction counts at once.
        v = VolumePresses(original: 0.5)
        check(v.reading(0.5625, at: 0) == true && v.reading(0.4375, at: 0.05) == false, "up then down at once")

        // At 100%, presses are read against the lowered home.
        v = VolumePresses(original: 1)
        check(v.reading(1, at: 0) == true && v.reading(0.875, at: 1) == false, "presses work from 100%")
        print("PASS: volume presses")
    }
}
