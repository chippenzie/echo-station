# EchoStation: Future work

Features and changes that are not in v1. This file is the one place for deferred work; `spec.md` only points here. Each entry says why it was deferred and what it would take to bring it back.

## Landscape layout

The iPhone app is portrait-only. The Figma landscape frame (node 2008-2) is a different arrangement from the portrait layout, not a rotation of it: LCD and tuning rail on the left, volume and transport on the right, presets across the bottom. Landscape is deferred as its own project.

## CarPlay additions

- **Favorites tab:** a CarPlay tab for "station, any year" favorites. The Settings spec dropped any-year station favorites (CHI-6), so whether this tab is still wanted is an open decision.
- **Tab title:** a "Stations · 1968" style title for the stations tab.
- **Static in the car:** skip the static effect (CarPlay currently uses the same static crossfade as the phone).

## Year-jump buttons

"Same station, previous/next year" buttons were considered and deferred. Only KYA has multiple broadcasts per year, and most stations have one broadcast per year they cover.

## Offline downloads

Would mean storing audio on device.

## iCloud sync

Presets and settings stay on device in v1.

## API backend and S3 + CloudFront

Move from the static catalog on GitHub Pages to a small API backend (for example a serverless API + Postgres) once the catalog grows or search, sync or accounts are needed, and move hosting to S3 + CloudFront. The v1 design rule stays: clients reach the catalog only through a `CatalogRepository` interface, and the JSON uses the same shapes the API will return (`spec.md` §7.2).

## Broad-crawl ingest

A broad-crawl mode for the pipeline's discover stage, beyond the targeted per-station Internet Archive searches.

## Android

Native Kotlin, against the same catalog and schedules. Scheduling happens in the pipeline (later the API), so clients only look up precomputed schedules and both platforms behave identically by construction. Until then, the shared parts (`/shared`, including the lookup golden fixtures) must stay platform-neutral.

## Break stitching

Breaks are switched off in the client: the schedules still contain jingle, commercial and static entries, but the resolver skips them (`includeBreaks: false`), so tuning in during a break plays the next program from its start (`spec.md` §4.1, §9.2).

To bring it back:
- Make end-of-stream advance to the next entry on the *same* station. Today `onFinished` calls `nextStation()`, which changes station. That is intended for programs, since the listener keeps moving through the year's dial, but it only matters once breaks are stitched in.
- Construct the resolver with `includeBreaks: true`.

Spots are short, so tune-time failures matter less once that works.

## Alarm clock radio

**What it was:** an alarm in Settings that wakes you to a chosen station and year. Each alarm had a time, repeat days and a source (a preset, or a station + year). At the wake time the app tunes in live mode to that station and year.

**Why it is deferred:** spike 3 (`spikes/alarmkit-stream/`, results in `spec.md` §12) could not schedule an alarm. AlarmKit authorization succeeded, but `AlarmManager.shared.schedule()` failed with `Error Domain=com.apple.AlarmKit.Alarm Code=0`, and the `com.apple.developer.alarm` entitlement was rejected by Xcode provisioning as "not a valid entitlement". The spike concluded AlarmKit needs an Apple-approved capability that is not available through the developer portal.

**Options to revisit:**
- **AlarmKit:** re-test the spike before applying for anything. The spike's entitlements file adds `com.apple.developer.alarm`, which Xcode rejected, and AlarmKit's documented setup is the usage description plus user authorization, so the failure may come from the spike's setup rather than a gated capability. This is unverified, and the spike needs a physical device. The `alarmUpdates` async sequence, starting audio when the alarm reaches `.alerting`, remains the preferred design.
- **Notification fallback:** schedule a `UNUserNotificationCenter` notification at the wake time. On tap, the app opens, seeks to the right offset and plays. Audio does not start until the user taps, and a notification is not a reliable alarm if the phone is silenced.

**Open questions:** whether the app should offer an alarm at all if audio cannot start hands-free.
