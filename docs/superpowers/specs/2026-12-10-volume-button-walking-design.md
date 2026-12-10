# Volume button walking

## Why

We tested swipe walking with a blind user. They couldn't tell by feel how far
to swipe on smooth glass. A button press can be felt, so one click is one
step. Button walking replaces swiping completely.

## What it does

- **Walking starts off.** Every launch starts with walking off, and the volume
  buttons control the volume as normal.
- **A double tap anywhere on the floor surface turns walking on.** The app
  says: "Walking on. Volume up steps forward, volume down steps back. Double
  tap to stop." Another double tap turns it off: "Walking off. Volume buttons
  are back to normal."
- **One press is one step.** It uses the existing `takeStep(forward:)`: one
  2.5 ft stride, the step tap, and the wall knock if a wall stops it. Holding a
  button still takes only one step. On the path, forward means along the
  route. Off the path, it's the way your head faces.
- **Swiping is gone.** A finger on the screen never moves the avatar. Taps keep
  working: one tap says the room, two toggle walking, three step on or off the
  path. Two fingers are still ignored.
- **The opening teaches it.** The explore intro, guided tour intro and
  tutorial say how to double tap and press. The start screen's "Explore on my
  own" line changes to match.

## Behaviour that used to need a finger down

- **Room names on entry** are kept. The check that settles you into a room
  runs the whole time walking is on, instead of only while touching.
- **"Say what's ahead when you stop"** is kept. It's spoken 0.7 s after your
  last press, if you walked at least a foot. The next press cancels it.
- **Touching the screen still stops the tutorial.**

## Removed

- **Swipe walking:** hold-to-walk and its speed curve, the flick handling in
  `FloorMapView`, and the "One flick, one step" setting.
- **Wind sound outside:** the setting, the sound and its code.
- **Stairs, half steps and the front door chime:** taken out completely.
  `FUTURE-IMPLEMENTATION.md` records how each worked and how to bring it back.
  - **Stairs:** you can stand on the stairs, but nothing takes you to the
    other floor. Directions and voice answers to a room on the other floor
    lead you to the stairs and then say "The upstairs can't be walked to yet."
    (Or "downstairs", from above.) *Our call.*
  - **Half steps:** directions plan whole steps only.
  - **Front door chime:** the repeating chime setting goes. The single chime
    when you walk through the front door stays.
- **Wording:** every "push up", "swipe", "hold still" and "finger down"
  instruction is rewritten for buttons, including the screen and VoiceOver
  hints, settings text and `DESIGN.md`.
- **Tests:** only the swipe parts go. The test helper walks with button steps
  (`takeStep`). Finger-based walking checks are deleted. The voice, route and
  head-motion tests keep running and pass.

## Guided tour

The tour has stops upstairs, and without stairs it can't reach them. The tour
covers the downstairs stops only. After the last one it says "That's the
downstairs. The upstairs is coming later."

## Approaches

1. **Watch the system volume (picked).** Watch the volume level for changes.
   Treat each change up or down as a press, set the volume straight back, and
   hide the volume pop-up with a hidden system volume view. This is the only
   way that works on the iPhone's own buttons without the camera.
2. **Camera capture buttons.** Apple's official API for volume buttons only
   works while a camera session is running. That means a camera permission
   prompt and the camera running the whole time. Ruled out.
3. **Headphone remote controls.** Play/pause or next and previous on
   headphones. This doesn't use the phone's own buttons, which is what the
   user test was about. Ruled out.

## Constraints

- **Detecting a press.** When walking turns on, the current volume becomes
  the home level. Each reported volume change is compared with home: above
  home is a step forward, below is a step back, and back at home is the app's
  own reset, which is ignored. After each press the volume is set back to
  home through the hidden system volume slider. Comparing with home rather
  than the last reading keeps the reset from counting as a press back, and
  counts two quick presses as two steps.
- **Volume at the ends.** At 100% or 0% a press changes nothing, so there's
  nothing to detect. Home moves one notch (1/16) in: 94% or 6%. The real
  volume comes back when walking turns off. Turning walking on at 0% also
  says "Volume is very low."
- **App Store.** Guideline 2.5.9 rejects apps that alter what the volume
  buttons do. Fine for Xcode runs, demos and internal TestFlight. Outside
  testers or the store risk a rejection. Setting the volume through the hidden
  slider is a common workaround with no official API, so a future iOS could
  break it.
- **Real device only.** The simulator has no volume buttons. The detection has
  to be checked on a phone, with and without VoiceOver and with headphones in.
- **Merging with the voice branch.** `voice-assistant` is still changing
  `Directions.swift` and `Answers.swift`. Expect conflicts there when the two
  branches meet.

## Left to the builder

- How to tell a held button (repeated changes about every 0.1 s) from two
  quick presses.
- Exactly where the volume-watching code lives and how it stops when the app
  goes to the background.
- Wording details beyond the lines quoted above.
- The step-by-step guide gives the next direction after 1 s of standing still
  (`Guide.pauseSeconds`). Someone pressing slowly may pause that long between
  steps and hear directions after every press. Check on a device and raise the
  pause if it's chatty.
