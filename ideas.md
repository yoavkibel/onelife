# Ideas for Weeks

Effort: **S** is a few hours, **M** is days, **L** is weeks, **XL** is a month or more or depends on something outside your control. Items marked ★ are the ones I'd do first.

## 1. Fixes and polish

- ★ Add an app icon. The asset catalog has none. (S)
- ★ Replace the `com.example.weeks` bundle ID before anything goes near TestFlight. (S)
- ★ Edit your profile after onboarding: birthdate, lifespan, hours, "more of". The only way to change them now is the debug reset. (M)
- Refresh `now` when the day changes while Home is open (`.NSCalendarDayChanged`). It currently updates only when the scene becomes active. (S)
- Limit the birthdate picker to a plausible range. It starts at `Date.distantPast`, and an age past the lifespan silently clamps to the last cell. (S)
- Handle outliving the estimate with its own copy instead of "0 weeks left". (S)
- Skip the 3-second grid animation when the user goes back to step 1. (S)
- Let a tap skip the reveal sequence on step 3. (S)
- Explain why the plus buttons go gray when the day reaches 24 hours. (S)
- Surface `context.save()` errors. `try?` drops them today. (S)
- Add custom entries to "What do you want more of?". (S)

## 2. Accessibility and platforms

- ★ Dynamic Type. Every font in `Typography` is a fixed size. (M)
- ★ Honor Reduce Motion for the grid formation, recolor and pulse. (S)
- VoiceOver: read the category breakdown on the grid, and mark the selected chip and mode toggle as selected. (S)
- Raise contrast on tertiary text (32% opacity) and offer patterns or labels so categories don't depend on shades of gray. (S)
- Light mode, plus a few alternate palettes. (M)
- Localization with a string catalog, including right-to-left layout and Hebrew. (M)
- iPad and Mac layouts. The project targets iPhone only. (M)

## 3. Performance and code health

- Cache the lived cells as one layer so the recolor animation only redraws future cells. Profile with Instruments first, since 4,680 rects may already be fine. (M)
- Compute `segments` once per change instead of on each `body` pass. (S)
- Version the SwiftData schema with a `VersionedSchema` and migration plan before the first release. (M)
- Store categories as a list so users can add their own without a new column per category. Do this together with the schema versioning. (M)
- Snapshot tests for `LifeGrid` and onboarding, UI test for the full flow. (M)
- CI that builds and runs tests on every push. (S)
- Move user-facing strings out of the views. (S)

## 4. A more truthful time model

The reveal number is the heart of the app, and it assumes every remaining week looks like today's, work included, at age 85.

- ★ Separate weekday and weekend hours. (M)
- ★ Life stages: school, work, retirement, each with its own typical day. Work hours drop to zero after a retirement age. (M)
- Vacation and holidays per year. (S)
- Chores, caregiving and exercise as categories, or user-defined ones. (M)
- A lifespan suggestion from public life tables by country and sex, clearly labeled as an average. (M)
- "Healthy weeks" shaded differently from total weeks. (M)
- ★ What-if slider: cut phone time by an hour and watch cells turn amber live. (M)
- Express free time in concrete units: summers left, Saturdays left. (S)

## 5. The grid as a place

- ★ Tap a week to see its dates and your age. (M)
- Pinch to zoom from a whole life to one year to one week. (L)
- Life chapters: color past ranges (school, a city, a job, a relationship). (M)
- Milestones and future plans pinned to specific weeks. (M)
- A one-line note or photo per week. (M)
- Weekly review: one question each week, "what was this one for?", stored in that cell. (M)
- Countdown to a chosen week, such as turning 30 or a launch date. (S)

## 6. Morning gate (Stage 3, already scaffolded)

`UserSettings` and `ChallengeResult` exist but nothing reads them.

- ★ Wake time and challenge picker in onboarding. (S)
- ★ Mental math challenge with adjustable difficulty. (M)
- ★ Alarm using AlarmKit (iOS 26 and later), with notifications as the fallback on 17 and 18. Notifications alone won't reliably wake anyone. (L)
- Pushup counter with Vision body pose detection. (L)
- QR or barcode scan of a code you stick in the bathroom, using `DataScannerViewController`. (M)
- More challenges: steps walked, photo of daylight, typing a sentence about today. (M each)
- Streaks and a history view from `ChallengeResult`, with a forgiving rule for missed days. (M)
- Show the week grid after finishing the challenge, with today's intention. (S)

## 7. App pauser and screen time

Apple has to grant the Family Controls entitlement for distribution, so request it early.

- ★ Request the entitlement. (S to file, XL to wait on)
- Block chosen apps until the morning challenge is done, using `FamilyControls` and `ManagedSettings`. (L)
- Pause screen: opening a chosen app shows your free weeks and waits a few seconds. (L)
- Daily limits and wind-down schedules with `DeviceActivity`. (L)
- Real phone usage next to your onboarding guess. Apple only lets this be drawn inside a `DeviceActivityReport` extension, so the app can show it but can't read the number. (L)

## 8. Goals

- Turn each "more of" choice into a weekly target you can check off. (M)
- Color a week's cell by whether you hit it. (M)
- HealthKit for exercise and sleep, so those log themselves. (M)
- Calendar integration to count planned time with friends and family. (M)
- Suggest one small action when a goal has been empty for two weeks. (M)

## 9. Outside the app

- ★ Home Screen and Lock Screen widgets: week number, weeks left, mini grid. (M)
- Weekly notification when a new life week starts, on your own birth weekday. (S)
- Share or export the grid as an image or a printable poster. (M)
- Apple Watch complication. (M)
- Siri and Shortcuts through App Intents ("how many weeks do I have left?"). (M)
- Live Activity during a focus session or the morning challenge. (M)
- iCloud sync and backup through SwiftData with CloudKit, which requires every attribute to have a default or be optional. (M)

## 10. Ambitious

- "Time with people" view: estimate how many visits you have left with a parent, given how often you see them. Needs gentle copy and an off switch. (M, high impact)
- Yearly retrospective built from your weekly notes, challenges and goals. (L)
- On-device reflection with Apple's Foundation Models framework: summarize a year of notes, suggest what to protect next week. Nothing leaves the phone. (L)
- Automatic time estimates from HealthKit, calendar and location, so the model updates itself. Heavy permissions, so each source should be opt-in. (XL)
- Shared grids for two people, showing overlapping weeks left. (XL)
- Spatial version on Vision Pro where your life is a wall you can walk along. (XL)
- A printed poster service that ships your grid with your chapters on it. (XL)

## Suggested order

1. Profile editing, app icon, accessibility basics, schema versioning.
2. Weekday/weekend and retirement in the time model, then the what-if slider.
3. Widgets. They put the app in front of you daily without any new permissions.
4. File the Family Controls request now, and build the morning gate while you wait.

## Worth deciding early

The app is about mortality. Decide how gentle it should be, whether users can hide "weeks left", and what it says after a bad week. Streaks and blocking can easily turn a reflective app into a nagging one.
