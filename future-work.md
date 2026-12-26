# EchoStation: Future work

Features that are not in v1. Each entry says why it was deferred and what it would take to bring it back.

## Alarm clock radio

**What it was:** an alarm in Settings that wakes you to a chosen station and year. Each alarm had a time, repeat days and a source (a preset, or a station + year). At the wake time the app tunes in live mode to that station and year.

**Why it is deferred:** spike 3 (`spikes/alarmkit-stream/`, results in `spec.md` §12) could not schedule an alarm. AlarmKit authorization succeeded, but `AlarmManager.shared.schedule()` failed with `Error Domain=com.apple.AlarmKit.Alarm Code=0`, and the `com.apple.developer.alarm` entitlement was rejected by Xcode provisioning as "not a valid entitlement". The spike concluded AlarmKit needs an Apple-approved capability that is not available through the developer portal.

**Options to revisit:**
- **AlarmKit:** re-test the spike before applying for anything. The spike's entitlements file adds `com.apple.developer.alarm`, which Xcode rejected, and AlarmKit's documented setup is the usage description plus user authorization, so the failure may come from the spike's setup rather than a gated capability. This is unverified, and the spike needs a physical device. The `alarmUpdates` async sequence, starting audio when the alarm reaches `.alerting`, remains the preferred design.
- **Notification fallback:** schedule a `UNUserNotificationCenter` notification at the wake time. On tap, the app opens, seeks to the right offset and plays. Audio does not start until the user taps, and a notification is not a reliable alarm if the phone is silenced.

**Open questions:** whether the app should offer an alarm at all if audio cannot start hands-free.
