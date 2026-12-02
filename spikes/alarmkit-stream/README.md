# Spike 3: AlarmKit + streamed audio

**Question:** Can an AlarmKit alarm start our streamed audio directly, or must the user
tap through first? This decides whether the alarm radio feature can play hands-free on wake.

**Success criteria:** an `AlarmKit` alarm fires and the app plays the archive.org stream
without any user interaction beyond setting the alarm.

**Expected outcome:** AlarmKit likely shows a system alert/notification that the user
dismisses, then the app comes to the foreground and starts audio — verify the actual UX.

## Running the spike

1. Open `AlarmKitStream.xcodeproj`.
2. Set an alarm 2–3 minutes from now using the in-app UI.
3. Lock the device or put it to sleep.
4. Observe whether audio plays automatically on the alarm, or whether a tap is required.

## What to measure

- Does the stream start without any user tap? (If so, v1 alarm is fully hands-free.)
- If a tap is required: what does the system alert look like, and does the app reliably
  receive a callback to start audio after the tap?
- Any restrictions on audio session activation from an AlarmKit callback.

## Recording results

Record answers in `spec.md` §12 (Open questions → Spike 3 results) and update the
alarm design in §9 accordingly.

## Notes

- Requires a **physical device** (AlarmKit does not work in the simulator).
- iOS 26 only; `import AlarmKit` will not build on older SDKs.
- The app needs `NSAlarmKitUsageDescription` in Info.plist (already included in project.yml).
