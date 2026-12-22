# Wake options: logic, pseudocode and difficulty

The seven ways to get through the morning gate (`ChallengeKind`). All seven have logic and screens in the code. This file describes how they work, ranks them by how hard they are to implement, and lists what is still missing.

**Object scan** has replaced the QR scan and is built. You pick any object at setup and point the camera at it in the morning. It has not been tried on a real iPhone yet.

**Brush teeth** now checks for brushing with body pose detection instead of only running a timer. It is built and has not been tried on a real iPhone either.

Anything proposed is marked **Proposed**.

## Ranking, easiest to hardest

| # | Option | Pass condition | Permission | Main difficulty | Status |
|---|---|---|---|---|---|
| 1 | Mental math | 5 correct answers | None | Problem generator and keypad | Built |
| 2 | One sentence | 3 or more words | None | Text input, and saving a `Moment` | Built |
| 3 | Walk | 100 steps | Motion & Fitness | Async callbacks, denied and unsupported states | Built |
| 4 | Daylight | 3 unbroken seconds of bright view | Camera | Choosing a brightness threshold that holds up in real rooms | Built |
| 5 | Pushups | 15 reps | Camera | Body pose detection and rejecting false reps | Built |
| 6 | Object scan | The registered object in view | Camera | Setup flow and a match threshold that works in morning light | Built, needs tuning on a phone |
| 7 | Brush teeth | 120 seconds of brushing | Camera | Telling brushing apart from a hand near the face | Built, needs tuning on a phone |

The ranking weighs new frameworks, permissions, failure states and how much testing needs a real phone. The last two are hardest because no Apple API answers "is this person brushing" or "is this my faucet". Both rest on thresholds that have to be tuned by hand.

## Shared logic

### The gate

One rule decides whether the app is locked (`Core/Challenges/MorningGate.swift`).

```text
isLocked(wakeMinutes, attemptDates, now):
    wake = today at wakeMinutes
    if now < wake: return false
    return no attempt in attemptDates falls on today
```

Any `ChallengeResult` from today unlocks, whether it was a success or a skip. The lock therefore runs from the wake time to midnight at the latest.

```text
RootView, checked on launch, on foreground and every 30 s:
    locked = gateEnabled AND isLocked(...)
    if locked OR celebrating: show GateView
    else:                     show AppShell
```

### The flow

```text
GateView:
    if celebrating:        MorningWonView          // streak and month calendar
    else if not started:   AlarmScreen             // "Start my challenge" sets started = now
    else:                  ChallengeRunner(chosen kind)

ChallengeRunner:
    current = switched ? mathSprint : kind
    show the screen for current, passing done, skip, switchToMath, close

finish(kind):
    if celebrating: return                         // ignore a second callback
    celebrating = true
    save ChallengeResult(kind, success: true,  duration: now - started)

skip(kind):                                        // after a confirmation dialog
    save ChallengeResult(kind, success: false, duration: now - started)
```

Rules every option follows:

- **A way out.** Every screen has "Skip today".
- **Math fallback.** Pushups, Object scan, Brush teeth, Walk, Daylight and Sentence offer "Switch to math". The result is recorded as math.
- **Trial mode.** "Try it now" runs the same screen with `isTrial = true`. Nothing is recorded.
- **Turning the gate on late.** If the wake time has passed, `GateGrace` records a skip for today first, so the app does not lock on the spot.
- **Streak.** Only successes count. One missed day in a row does not break it.

### Adding a new option

```text
1. Add a case and title to ChallengeKind
2. Write the logic in Core/Challenges/ as a ChallengeSession (completed, goal, isComplete)
3. Write the screen in Features/Gate/ with done, skip and, if it can fail, switchToMath
4. Add the branch in ChallengeRunner
5. Add the text in AlarmScreen, ChooseChallengeView and the onboarding ChallengeStep
6. Add tests for the logic
```

## The options

### 1. Mental math

Files: `MathSprint.swift`, `MathScreen` in `MorningViews.swift`.

```text
makeProblem(difficulty):
    easy:   a, b in 2...9             -> a + b
    medium: a in 20...99, b in 11...a -> a + b or a - b   // never negative
    hard:   a in 12...29, b in 3...9  -> a × b

state: completed = 0, goal = 5, problem = makeProblem(stored difficulty, default medium)

on digit: append, up to 4 characters
on delete: drop the last character
on check:
    if answer == problem.answer:
        completed += 1
        if completed == goal: done()
        else: problem = makeProblem(difficulty)
    clear the answer                 // a wrong answer keeps the same problem
```

Difficulty is set in Settings and kept in `UserDefaults` under `mathDifficulty`.

### 2. One sentence

Files: `DaySentence.swift`, `SentenceScreen.swift`.

```text
isEnough(text): count of whitespace-separated words containing a letter >= 3

on every keystroke: enable "That's my day" only if isEnough(text)
on save:
    if already saved OR not isEnough(text): return
    if not trial:
        save Moment(kind: rested,
                    title: text with extra spaces removed,
                    detail: "What today is for")
    done()

above the button: show the latest sentence from an earlier day, if there is one
```

It checks length only, so any three words pass.

### 3. Walk

Files: `StepWalk.swift`, `WalkScreen.swift`. Uses `CMPedometer`.

```text
on appear:
    if step counting is unavailable: show "can't count steps"; return
    if permission is denied or restricted: show "allow in Settings"; return
    pedometer.startUpdates(from: now)          // asks for permission the first time

on update (background queue, so hop to the main actor):
    if error: show the denied state
    completed = min(100, max(completed, steps))     // never goes down
    if completed == 100: stop updates; done()

on disappear: stop updates
```

Closing the screen and reopening it starts again from zero.

### 4. Daylight

Files: `DaylightMeter.swift`, `DaylightScreen.swift`, `ChallengeCamera.swift`.

```text
for each back camera frame:
    brightness = EXIF BrightnessValue of the frame      // accounts for exposure
    if brightness < 4.0:
        brightSince = nil; completed = 0                // the streak restarts
    else:
        brightSince = brightSince or now
        completed = min(3, whole seconds since brightSince)
        if completed == 3: done()
```

No frame is saved.

### 5. Pushups

Files: `PushupCounter.swift`, `PoseCamera.swift`, `PushupScreen` in `MorningViews.swift`. Uses Vision.

```text
for each front camera frame:
    body = Vision human body pose
    angle = nil
    for side in [left, right]:
        need shoulder, elbow, wrist, hip with confidence > 0.3
        convert the 0...1 points to pixels
        if |shoulder.x - hip.x| <= |shoulder.y - hip.y|: continue   // standing, not a pushup
        angle = angle at the elbow(shoulder, elbow, wrist); stop
    counter.update(angle)

counter.update(angle):
    if angle is nil: down = false; startedUp = false     // lost sight, drop the rep
    else if angle >= 150:                                // arms straight
        if down: completed += 1
        down = false; startedUp = true
    else if angle <= 100 AND startedUp:                  // arms bent
        down = true
    if completed == 15: done()
```

The gap between 100° and 150° stops a wobble from counting twice. The torso check means the phone has to see you roughly side-on.

### 6. Object scan

Files: `ObjectMatch.swift` (logic), `ObjectScanScreen.swift` (morning and setup screens), `ChallengeCamera.swift`.

It uses a Vision feature print (`VNGenerateImageFeaturePrintRequest`): a list of 768 numbers describing an image. Two pictures of the same thing give a small distance. It works for any object. Vision's named labels (`VNClassifyImageRequest`) do not, since they have no pencil, toothbrush or mirror.

```text
setup (from "Morning challenge" or onboarding):
    ask for a name: suggestions "Faucet", "Toilet", "Pencil", "Coffee maker", or type your own
    references = []
    ask for 5 shots, each from a slightly different distance or angle:
        print = featurePrint(center square of the frame)
        if references and min distance(print, references) > SAME_MAX:
            say "That looks different, try again"
        else: references.append(print)
    ask for 1 shot of the room, pointed away from the object:
        away = min distance(room, references)
    spread = largest distance between any two references
    if away - spread < MARGIN:
        say "Too hard to tell apart. Move closer or pick something else"; start again
    threshold = min(MATCH_MAX, spread + (away - spread) / 2)      // SAME_MAX 0.6, MARGIN 0.15, MATCH_MAX 0.65
    store name, references, threshold, request revision

morning:
    if nothing is stored: show "No object yet" and offer math
    hits = 0
    about 3 times a second:
        print = featurePrint(center square of the frame)
        if min distance(print, references) <= threshold: hits += 1
        else: hits = 0
        if hits == 4: done()          // about 1.3 s of steady match
```

- **Storage.** Only the feature prints are saved (about 4 KB each), with `NSKeyedArchiver` in `UserDefaults`. No photos.
- **Revision.** Pin `VNGenerateImageFeaturePrintRequestRevision2` (available from iOS 17). Prints from different revisions cannot be compared.
- **No migration.** Keep the raw value `qrScan` in `ChallengeKind` and change only the title and text. Stored settings and history stay valid.
- **Existing QR users** have no references, so they get "No object yet" and math until they set one up.
- **Tuning.** `SAME_MAX`, `MARGIN` and `MATCH_MAX` are starting guesses. Debug builds show the live distance and threshold on the scan screen. Test with the same object in daylight and by lamp, and with similar objects.

Limits: the print covers what is around the object too, so a moved object or very different light can fail. A similar faucet elsewhere may pass. Small objects such as a pencil must fill the frame, and can be left by the bed.

### 7. Brush teeth with body pose

Files: `BrushDetector.swift` (logic), `BrushScreen.swift`, `PoseCamera.swift`, which now reports joints for both this and pushups.

The phone stands by the sink, front camera facing you, head and shoulders in view. Body pose has no mouth point, so the mouth is estimated just below the nose.

```text
for each front camera frame (about 10 a second is enough):
    need nose, both shoulders, and at least one wrist, confidence > 0.3; else reading = nil
    scale = distance(leftShoulder, rightShoulder)       // makes distance from the phone not matter
    mouth = nose moved toward the shoulder midpoint by 0.15 * scale
    wrist = the wrist closest to mouth                   // either hand
    reading = which hand, (wrist - nose) / scale, and distance(wrist, mouth) / scale

detector.update(reading, time):
    if reading is nil or mouthDistance > NEAR (start at 0.6):
        window.clear(); brushing = false; return          // keep the seconds already earned
    if the hand changed: window.clear()                  // a jump, not a stroke
    window.add(reading position, time); drop entries older than 1.5 s
    moving = spread of wrist positions in window >= MIN_MOVE (start at 0.03)
    brushing = moving OR electricToothbrush
    if brushing: earned += min(time - lastTime, 0.5)      // a stall cannot add a big jump
    if earned >= 120: done()
```

- **Measuring from the nose** means that walking or swaying does not count as brushing.
- **Pauses** to spit or rinse stop the clock but never reset it.
- **Electric toothbrushes** barely move the wrist, so choosing Brush teeth asks which kind you use (`electricToothbrush` in `UserDefaults`).
- **Screen:** camera preview, the existing ring showing seconds earned, "Keep brushing" or "Keep the brush moving", "Switch to math" and "Skip today".
- **Tuning.** The 0.15, `NEAR` and `MIN_MOVE` values are starting guesses. Debug builds show the live readings on the brushing screen.

It can still be fooled: a hand shaking by your mouth passes. It checks the motion, not the toothbrush. `VNDetectFaceLandmarksRequest` would locate the mouth more precisely if the estimate proves too rough.

## What is missing

### A. Nothing actually wakes you

The morning reminder is a normal local notification with the default sound, so it can be silenced or slept through. A real alarm needs AlarmKit (iOS 26 and later), noted in [ideas.md](ideas.md). That is a separate piece of work, harder than any option above, and Apple's current documentation should be checked before designing it.

### B. Daylight can be impossible

In winter the sun may not be up at the wake time, and "Switch to math" is then the only way through. The 4.0 threshold also needs checking on real phones, both indoors by lamps and outdoors on overcast mornings.

### Done

- Camera and motion permission is asked when a challenge is chosen, not on the first locked morning.
- Picking Object scan in onboarding opens its setup, with "Later" allowed.
- The save button says "Set for tomorrow" only when the change really starts tomorrow, and "Save" before the wake time.
- The pushup camera checks for a front camera before asking permission.

## Testing

The challenge logic has unit tests in `WeeksTests/`. The simulator has no camera or step counter, so the Object scan, Brush teeth, Daylight, Pushups and Walk screens need a real iPhone.

```sh
xcodebuild test -project Weeks.xcodeproj -scheme Weeks -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```
