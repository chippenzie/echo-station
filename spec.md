# EchoStation: Spec (DRAFT v0.19)

> Status: spec complete enough to start M0. Remaining unknowns are listed in §12 and get resolved by the M0 spikes.

## 1. Overview
A native iOS app (with CarPlay) that plays archived radio broadcasts from the 1960s and 1970s.
Listeners either "tune in" to a station as if it were live, or browse and play individual broadcasts on demand.
Android (native) follows later.

## 2. Goals and non-goals
**Goals**
- Feel like real radio: turn the dial, land mid-broadcast, hear DJs, jingles, ads and news.
- Work well in the car through CarPlay.
- Keep infrastructure light: start as a personal project, but design so it can grow into a public app.

**Non-goals (v1)**
- Hosting or uploading our own audio (content comes from public archives).
- Social features.
- Android (planned later, so the shared parts must stay platform-neutral).

## 3. Users and audience
- Phase 1: personal use and portfolio piece.
- Phase 2: public App Store release. Needs a rights/licensing review first (see Risks).

## 4. v1 feature set
- Live mode dial and library mode (below).
- Favorites (stations and station+year presets), stored on device (iCloud sync later).
- Now-playing details: station, air date, DJ, source attribution.
- Sleep timer, plus an alarm-clock radio that wakes you to a chosen station and year.
- Lock screen and CarPlay controls.
- **Deferred:** offline downloads (would mean storing audio on device).

**UI direction:** a retro tuner dial for live mode (station dial plus year dial, static between stations); clean modern lists for the library and for CarPlay.

## 4a. Listening modes
### 4.1 Live mode (the dial)
- The listener picks a **year** (year dial) and a **station** (station dial). The station dial shows only stations with material for that year (± a small tolerance for curated channels).
- The app drops them into whatever is "on air" right now.
- **Clock-mirrored with loop fallback:** at 6:49pm on a Tuesday, the station plays material that aired around a Tuesday evening in that station's era. When the archive has no match for that time slot, it fills from the station's general loop.
- No skipping or seeking within a broadcast in live mode (seek buttons change stations; see §4b).
- **Shared timeline for free:** schedules are precomputed by the pipeline and keyed to the local clock. Everyone tuned to the same station and year in the same time zone hears the same moment, with no streaming server.

### 4.2 Library mode (on demand)
- Browse and search broadcasts by station, year, city, DJ and type.
- Full playback controls: play, pause, seek, skip.

## 4b. Screens (iPhone)
### Navigation
Tab bar: **Radio · Library · Favorites · Settings**. A mini-player bar sits above the tab bar on every tab except Radio while something is playing.

### Radio tab (live mode)
```
   1964  1965  1966 [1968] 1969  1970      ← year strip
┌───────────────────────────────────────┐
│ FM 1          88.7 MHz                │  ← LCD display (physical bezel)
│ WABC  New York, NY                    │
│ ─────────────────────────────────     │
│ NOW PLAYING                           │
│ WABC New York – Dan Ingram  ▌▌▌▌      │
└───────────────────────────────────────┘
   TUNING              FM  87.5 — 108.0
   │  │  │  │  │  │  ┃  │  │  │  │  │  │  ← frequency scale
   88          98              108         ← station at real freq; ┃ = red bar
        |◀◀      ( ◉ tune knob )      ▶▶|      ← seek buttons
```
- **Year strip:** swipeable row of years (1960–1979). Years with no material for any station are greyed and skipped. Changing the year rebuilds the scale with that year's stations.
- **LCD display panel** (decided in M2 UI work, sits between year strip and dial): a physical sage-green LCD in a dark bezel showing:
  - Band label ("FM 1" / "AM") + "STEREO  •  LOC" when a station is tuned
  - Frequency of the selected station (large monospaced numerals) + unit
  - Station call sign and city
  - "NOW PLAYING" label (always shown; keeps panel height stable across power states)
  - Stream title + DJ name + animated VU bars when powered and playing
  - Loading spinner while stream is buffering; static staircase bars when off
  - Fixed palette independent of decade/year: sage green face `#b1c28a`, dark green text `#263b29`, dark outer bezel `#0a0d0b`
- **Band filter button:** toggles between FM and AM only. FM shows the 88–108 MHz scale; AM shows the 520–1700 kHz scale.
- **Tuning scale (decided in M2 UI work):** a fixed, non-scrolling frequency scale showing the entire active band (FM: 88–108 MHz; AM: 520–1700 kHz). A red vertical bar moves along the scale to mark the selected station's real frequency position. Station positions are shown as subtle accent-colored ticks on the rail. Tapping anywhere on the scale tunes to the nearest station. Curated channels (no real frequency) are excluded from the scale in the current implementation.
- **Tuning feel:** tapping the scale or pressing prev/next snaps to the nearest station; the red bar animates to the new position with a spring transition. Haptic detent clicks per station are planned (see M2 checklist).
- **Seek buttons (◀◀ / ▶▶)** on either side of the knob jump to the previous/next station on the scale for the current year, like seek on a car radio:
  - **Three-phase crossfade** (decided in M2.3): Phase 1 (~0.25 s) fades the current station to silence while static noise fades in simultaneously; the outgoing stream is then cancelled (not merely paused) so a slow-loading stream can never start playing after the user has moved on. Phase 2 holds static while the new stream loads and seeks to the right offset (typically 1.5–4 s on archive.org). Phase 3 (~0.3 s) fades the new station in while static fades out. Static is generated locally (white noise, not streamed), so it plays instantly. Only one stream is ever playing at a time; rapid station changes are handled by a generation counter that cancels superseded load operations immediately.
  - **TODO (loading timeout):** archive.org streams occasionally stall indefinitely during Phase 2 — the stream never fires its `.readyToPlay` callback and the 10-second timeout is the only escape. This should be addressed with a shorter per-attempt timeout, retry logic, and/or a progress indicator so the user knows the stream is loading.
  - Seek wraps around: ▶▶ on the last station goes to the first, so the curated band is part of the loop.
  - **Buttons are disabled when only one station exists for the selected year** (decided in M2.3).
  - **Same behaviour everywhere:** next/previous on the lock screen, headphones and CarPlay step through stations in the current year, exactly like the on-screen buttons (`MPRemoteCommandCenter` next/previous track).
  - VoiceOver: "Next station" / "Previous station", announcing the station name on arrival.
- **Main controls bar (Figma 2003:7, implemented in M2):** a physical-style controls section below the dial containing:
  - **VOLUME knob** (left): interactive drag gesture — drag up to increase, down to decrease; rotates 0°–270°; range 0.0–1.0, persists across station changes.
  - **PLAY button** (center): toggles power. Visually dims when off (matching the disabled prev/next style) but remains tappable at all times.
  - **Prev/next buttons**: previous/next station.
  - **RANDOM button**: tunes to a random station from the full catalog across all years; automatically switches the year strip and band filter to match the selected station.
  - **SCAN button**: activates scan mode (see below); button fills with the decade accent color while scanning.
- **Scan mode (implemented in M2 via dedicated SCAN button):** when SCAN is active, the app steps through stations automatically — AM stations in ascending frequency order, then FM stations in ascending frequency order, within each year; then advances to the next year. Each station plays for a user-configurable dwell time (default 10 s). Pressing SCAN again stops scanning and stays on the current station. Years with no AM or FM stations are skipped.
- **Preset buttons (Figma 2003:8, implemented in M2):** a row of 6 numbered buttons below the main controls. Each button saves a station + year pair.
  - **Save:** hold a button for 2 seconds while the radio is on. The pilot light blinks 3 times to confirm. The button border and pilot light take on the accent color of the saved station's year (not the currently browsed year).
  - **Recall:** tap a saved button while the radio is on. If already tuned to that station, tap is a no-op.
  - **Erase:** hold a button for 2 seconds while the radio is off. The pilot light blinks 3 times to confirm erasure.
  - **Press feedback:** the accent border dims to the standard divider color while a finger is held down on a saved button, returning on lift.
  - **Radio off:** tapping a preset while off is a no-op.
  - Presets reset on app launch for now; persistence is planned for a later milestone.
- **ON/OFF power button** (decided in M2.3): a physical-style button labeled "ON" or "OFF" (like a vintage receiver). Pressing OFF cancels and releases any active or loading stream — not just pauses — so no background stream can start playing while the radio is off. Pressing ON re-tunes from scratch to the correct clock position; if the same broadcast is still on air it seeks into it, otherwise it loads a fresh stream. The dial and station info dim to 30% opacity while off. The LCD panel stays the same size in both states — "NOW PLAYING" always shows, stream content goes blank when off — to prevent layout shifts.
- **Station info** under the dial: call sign, city, year, DJ and day part, when known. Tapping it opens Now Playing.
- **Session persistence** (decided in M2.3): the app saves the last-tuned station (by ID, not list position) and year to device storage on every tune. On next launch it restores the same station and year and seeks into the right offset, so the radio picks up close to where you left off.

### Now Playing (full screen, opened from station info or the mini-player)
- Station artwork/logo, call sign, city, frequency.
- Air date (shown with its precision, e.g. "Summer 1968" when only approximate) and DJ.
- **Source:** "From the Internet Archive", with links to the item page and the uploader.
- Controls: live mode shows play/stop and previous/next station (no seeking within a broadcast), plus a favorite toggle; library mode adds scrubber, ±15 s and next part.
- No "up next" or context notes in v1. The schedule lookup still returns what's next, but only so the app can prefetch it.

### Library tab
Sections, top to bottom, with search at the top (station, DJ, city, year):
- **Featured:** a handful of hand-picked broadcasts (flag set in the review UI).
- **By station:** station list → years → broadcasts.
- **By year:** 1960–1979 → broadcasts.
- **Special events:** news and special event broadcasts.
- **Jingles & ads:** short clips, playable as a shuffled reel.

A broadcast row shows station, date, DJ and duration. Tapping plays in library mode. Multi-part recordings show "Part 1 of 3" and continue automatically.

### Favorites tab
- Two kinds:
  - **Presets** (station + year, e.g. "KYA 1968") tune live mode to exactly that.
  - **Stations** (any year) tune to the station in the currently selected year, or its nearest year with material.
- Added from the heart on the Radio tab and Now Playing (choose "this station" or "this station in 1968"). Reorder by drag; swipe to delete.
- Presets also appear as one-tap buttons in CarPlay.

### First launch
A 3-step intro (skippable), then the dial:
1. "Tune into the past": the dial; turn it to find stations.
2. The year strip: pick any year from 1960–1979.
3. The library: browse and replay individual broadcasts.

The intro ends on the dial, tuned to a default preset (e.g. WABC 1968) with play ready.

### Settings tab
- **Alarm:** create and edit alarms. Each has a time, repeat days and a source (a preset, or a station + year). Built on AlarmKit (§9).
- **Sleep timer:** also reachable from a moon button on Now Playing. Options: 15 / 30 / 45 / 60 / 90 min. Audio fades out over the final minute, then stops.
- **Tuning static:** volume slider and an off switch. *(Assumed.)*
- **Support EchoStation:** tip jar.
- **Analytics:** on/off (default on, anonymous). *(Assumed.)*
- **About:** credits, Internet Archive attribution, takedown contact, catalog version.

## 4c. CarPlay
Built from CarPlay audio templates (`CPTabBarTemplate`, `CPListTemplate`/`CPGridTemplate`, `CPNowPlayingTemplate`). Live radio only; no library in the car.
- **Favorites tab:** presets and stations as large one-tap items.
- **Stations tab:** every station with material in the **last-used year** (whatever year was last selected on the phone, persisted). The tab title shows the year, e.g. "Stations · 1968".
- **Now Playing:** the standard template with station, year, DJ and artwork. Previous/next buttons seek to the previous/next station in the last-used year, matching the phone. Favorites stay one tap away in the Favorites tab.
- No static or tuning-strip effects in the car: switching stations is a clean crossfade.

## 4d. Art direction
**Direction: 70s hi-fi receiver.** Think of a high-end stereo receiver from the mid-70s: a brushed-silver faceplate, a long black-glass dial window with a backlit frequency scale, a white needle, and heavy machined knobs.

**Rendering: lightly dimensional.** Mostly flat, illustrated shapes with a few touches of depth: a soft sheen on the dial glass, a subtle bevel and highlight on the knob, a faint glow around the backlit numerals and needle. No photoreal textures. Built in SwiftUI (shapes, gradients, Canvas) rather than bitmaps where possible, so it scales and themes cleanly.

**Era shift: snap by decade.** Same radio for every year; only the **backlight color** changes. Years 1960–1969 get a warm amber backlight (tube-radio glow), and 1970–1979 get the classic receiver blue. There's no blending between them: crossing from 1969 to 1970 on the year strip does a short (~300 ms) crossfade of the glow. Faceplate and typography stay constant.

**Palette (starting point)**
| role | value |
|---|---|
| Faceplate | brushed silver `#C9C9C4`, edges `#8A8A86` |
| Dial glass | near-black `#0D1416` |
| Backlight, 1970s | blue `#5FD3E0`, ticks `#2C7D88` |
| Backlight, 1960s | amber `#F2B55A` (to tune), ticks around `#7A5B2D` |
| Needle | off-white `#F2F2EE` |
| Labels on faceplate | charcoal `#1A1A18` |

**Typography:** **DIN Alternate Bold** (system font, no bundling needed) for the faceplate, section headers, and year strip — a Germanic industrial standard typeface used extensively on 70s equipment labeling, with the right squared, wide feel. SF Monospaced for LCD display and dial frequency numerals. SF Pro everywhere else for readability.

**Beyond the Radio tab: accents everywhere.** Library, Favorites and Settings use standard iOS layouts and controls, but take on the palette:
- the current decade's backlight color as the app tint
- silver and charcoal surfaces in light mode; the dial glass color as the dark-mode background
- receiver-style lettering for section headers

The mini-player looks like a slim slice of the dial window.

**Light and dark mode:** the dial window is always dark glass. The faceplate is silver in light mode and graphite (`#2A2A28`) in dark mode.

**Accessibility:** both backlight colors must keep 4.5:1 contrast for text on the dark glass. Reduce Motion disables the glow animation and needle inertia. All controls get VoiceOver labels; the tuning scale is adjustable with VoiceOver swipe up/down to step between stations. Dynamic Type applies everywhere except the dial graphics.

**App icon:** a close-up of the backlit dial window and needle (to explore).

## 5. Content
### 5.1 Seed content (from a survey of the Internet Archive, Dec 2026)
A search for audio matching "aircheck" with dates 1960–1979 returned about 1,160 items. In the 200 most-downloaded, the stations with the most material were KYA San Francisco (37 items, 1967–79), KMPX San Francisco (12), WABC New York (10, 1962–78), XERB (9), KSAN (9), KHJ Los Angeles (8), WCBS, KMET, KFRC, WNEW and WRKO. Many more items exist without date metadata.

**Recommended first slice:**
- **KYA San Francisco**: the deepest dated run, a good stress test for the year dial and clock-mirrored matching.
- **WABC New York**: iconic Top 40 station spanning both decades.
- **"60s/70s Top 40" curated channel**: mixes everything approved, so live mode always has something to play while station coverage stays thin.
- A pool of era jingles and commercials (PAMS jingles etc.) for breaks.

### 5.2 Scope
- **Source:** public archives only (e.g. Internet Archive airchecks and collections). Audio streams from the source; we store metadata only.
- **In scope:** music radio airchecks, news and special events, vintage commercials and jingles.
- **Out of scope (v1):** old-time radio dramas.
- **Stations:**
  - *Historical stations*, built from airchecks of a real station (e.g. WABC New York, 1968).
  - *Curated channels*, grouped by era or format and mixing many sources (e.g. "60s Top 40").
- Commercials and jingles fill breaks between programs in live mode (see §9).

## 6. Platforms
- iOS first, native (Swift/SwiftUI), **minimum iOS 26**, with CarPlay audio app support.
- Android later, native (Kotlin). Scheduling happens in the pipeline (later the API), so clients only look up precomputed schedules and both platforms behave identically by construction.

## 7. Architecture
### 7.1 v1: static catalog, no server
- **Catalog pipeline (TypeScript/Node):** queries Internet Archive metadata (advanced search + item metadata APIs), auto-parses station, air date and time of day from identifiers, titles and descriptions, and writes draft entries to a local store (SQLite).
- **Review tool (small local web UI):** served by the pipeline (e.g. Vite + React front end on a local Node server). Table of draft entries with inline audio preview; fix station, date, time and type, then approve or reject. A `publish` command exports approved entries to the catalog JSON. TypeScript types for the catalog are shared with the future API.
- **Hosting:** GitHub Pages for now (publish = push to a `gh-pages` branch or a separate data repo); planned move to AWS S3 + CloudFront. Publishing goes through a `PublishTarget` interface (`GitHubPagesTarget`, later `S3Target`), and clients read one configurable base URL, so the move is a config change.
- **Published catalog:** versioned JSON files (e.g. `catalog/v{n}/stations.json`, `broadcasts.json`, plus a `manifest.json` that points to the current version).
- **Scheduler (in the pipeline):** after publishing the catalog, the pipeline generates live schedules (see §9) and publishes them alongside it.
- **Clients:** fetch the manifest on launch, download the catalog when the version changes, fetch schedules for the station/year being played (cached), and look up what's on now. No scheduling logic on device.
- **Audio:** always streamed straight from the archive's URLs. We never host, proxy or transcode audio. *(Spike 1 confirmed: archive.org returns HTTP 206 Partial Content on all tested files, so `AVPlayer` can seek to any byte offset directly. Time-to-audio from a cold seek is 1.5–4.0 s. No proxy or server-side caching is needed.)*

### 7.2 Later: small API backend
- Expected move once the catalog grows or search, sync or accounts are needed (e.g. serverless API + Postgres).
- **Design rule for v1:** clients reach the catalog only through a `CatalogRepository` interface, and the JSON uses the same shapes the API will return. Moving from the CDN to the API then changes one implementation, not the app.

### 7.3 iOS client (proposed)
- Swift + SwiftUI, AVFoundation (`AVPlayer`/`AVQueuePlayer`) for streaming, `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter` for the lock screen.
- CarPlay via the CarPlay audio app templates (`CPListTemplate`, `CPNowPlayingTemplate`).
- Local persistence for the cached catalog and favorites (SwiftData).
- Alarm clock radio via AlarmKit (iOS 26).
- Modules: `Catalog` (repository + cache, incl. schedules), `NowPlayingResolver` (schedule lookup), `Playback`, `UI`, `CarPlay`.

**Implemented in M2 (Swift package decisions):**
- Catalog JSON and schedule JSON files are embedded directly inside Swift packages as `Bundle.module` resources (not `Bundle.main`), avoiding the need to wire files through the Xcode project. `Catalog` package owns `catalog.json`; `NowPlayingResolver` package owns the per-station-year schedule files.
- Station sorting on the dial: AM stations ordered by ascending frequency → FM stations ordered by ascending frequency → curated channels at the end. Curated channels have no frequency and sit in their own segment at the right end of the scale.
- Static noise for the tuning crossfade is generated on-device by `AVAudioEngine` + `AVAudioSourceNode` (white noise, amplitude ±0.12). No audio file is needed; it plays instantly at the start of a station switch.
- `PlaybackController` exposes a `volume: Float` property and an `onPlaying` one-shot callback, used by the ViewModel to coordinate the three-phase crossfade without external state.
- Session persistence uses `UserDefaults` keyed on station ID and year (not array index, which can shift if the catalog changes).

## 7a. Pipeline: what the source metadata looks like
From a sample of KYA, KFRC, KGO and KCBS items on the Internet Archive (Dec 2026):
- **Station and city** are usually in the identifier (`KYA_San_Francisco_06-05-70`, `kfrc-san-francisco-rick-shaw-1-17-77`), with mixed case and separators.
- **DJ name** sometimes appears between city and date; usually it's absent.
- **Dates** are often two-digit years in mixed formats (`MM-DD-YY`, `M.D.YY`); the century must be inferred. The same station shows up in multiple eras (KYA 1969 and KYA 1994), so the date-range filter matters.
- **Time of day is almost never present.** Clock-mirrored matching depends on recovering it some other way.
- Some items are compilations or retrospectives, not single broadcasts.

## 7b. Pipeline stages
1. **Discover:** targeted Internet Archive searches per seed station (call sign + city + "aircheck", date range 1960–1979). Saved queries live in `pipeline/config/stations.yaml`. A broad-crawl mode comes later.
2. **Fetch metadata:** item metadata + file list for each hit. Keep audio files only (MP3/OGG derivatives preferred for streaming). **Each audio file becomes one Broadcast**; files from the same item are linked (`archiveItemId`, `partIndex`).
3. **Parse:** extract station, city, DJ and date from identifier, title and description using a set of ordered regex rules with tests. Two-digit years resolve to 19xx when that falls inside the station's known era. Every parsed field records its source and confidence.
4. **Resolve time of day,** in priority order:
   1. **File/item metadata**, if it has an explicit broadcast date/time
   2. **Transcript time checks:** speech-to-text over the recording; find DJ time checks ("it's 7:15 on KYA") and station IDs; derive air start = time check − offset into file
   3. **Reviewer** sets it by ear
   4. **Unknown**, then the item is eligible only for the loose scheduling tiers
   
   **Engine:** local Whisper via whisper.cpp (runs on the dev Mac; no API cost). Words with timestamps are needed to compute offsets.

   Transcription downloads audio temporarily for processing only. Nothing is stored or re-hosted beyond the transcript text.
5. **Draft store:** SQLite, one row per Broadcast plus evidence (parsed fields, transcript hits).
6. **Review (local web UI):** approve, reject or edit each draft (see 7c).
7. **Publish (button in the review UI):** export approved Broadcasts → catalog JSON, validate against `/shared` schemas, generate schedules (§9), write manifest, push to the hosting target. Shows a diff summary (added/removed/changed) and asks for confirmation first.
8. **Link check (nightly):** HEAD-request every audio URL; mark failures and alert. Broken items are dropped at the next publish.

Files play **as-is**: no trim points or edits.

## 7c. Review UI
- **Queue view:** a table of drafts filterable by station, year, status and confidence; low-confidence fields highlighted.
- **Item view:** audio player (streams from the archive), parsed fields with their source, transcript with time-check hits marked (click to jump), editable station/date/time/type/DJ/notes, approve/reject.
- **Publish button:** runs the publish stage with a dry-run diff first.
- **Bulk actions:** approve all high-confidence entries for a station; set type for a selection (e.g. mark a batch as jingles).
- **Coverage view:** for each station × year, how many approved hours exist per day part, to spot gaps in live mode.

## 8. Data model
All times in a broadcast's **local time at its station**, stored with an IANA time zone.

**Station**
| field | type | notes |
|---|---|---|
| id | string | slug, e.g. `wabc-1968` |
| kind | enum | `historical` or `curated` |
| name | string | "WABC 77" |
| callSign, city, frequency | string? | historical stations only |
| eraStart, eraEnd | year | e.g. 1966–1969 |
| timeZone | string | IANA, e.g. `America/New_York` |
| format | string | "Top 40", "Progressive FM", "News" |
| description, artworkURL | string? | |

**Broadcast** (one archived recording)
| field | type | notes |
|---|---|---|
| id | string | stable id (archive identifier + file) |
| archiveItemId | string | Internet Archive item |
| partIndex | int? | order within a multi-file item |
| stationIds | [string] | historical station, plus any curated channels it appears on |
| type | enum | `aircheck`, `news`, `special_event`, `commercial`, `jingle` |
| title | string | |
| airDate | date? | may be unknown or approximate |
| airDatePrecision | enum | `exact`, `month`, `year`, `unknown` |
| airStartLocal | time? | time of day it aired, if known |
| dayPart | enum? | `morning`, `midday`, `afternoon`, `evening`, `overnight` (fallback when exact time unknown) |
| timeSource | enum | `metadata`, `transcript`, `reviewer`, `unknown` |
| durationSec | int | |
| audioURL | URL | direct stream URL at the archive |
| sourcePage | URL | archive item page (attribution) |
| djNames | [string] | |
| notes | string? | reviewer notes (not shown in v1) |
| featured | bool | shown in Library → Featured |
| musicContent | enum | `none` (talk/news/ads), `telescoped` (songs cut), `full` (complete songs). Set in review. |
| reviewStatus | enum | `approved` only appears in the published catalog |

**Schedule** (one per station + year, published as `schedules/{stationId}/{year}.json`)
| field | type | notes |
|---|---|---|
| stationId, year | | |
| catalogVersion | int | |
| rotationWeeks | int | e.g. 4: week to use = ISO week number mod 4 |
| weeks | [[ScheduleEntry]] | each week covers Mon 00:00 → Sun 24:00 local |

**ScheduleEntry**: `startSec` (seconds from Monday 00:00), `broadcastId`, `kind` (`program`, `break_spot`, `static`), `durationSec`.

**CatalogManifest**: `version`, `generatedAt`, file URLs and checksums for the catalog and each schedule file.

**On-device only:** `Favorite { stationId | broadcastId, addedAt }`, `PlaybackPosition { broadcastId, positionSec }` (library mode resume).

## 9. Scheduling algorithm (live mode)
Scheduling runs **in the pipeline** (TypeScript), not on device. It moves to the API later with the same code.

### 9.1 Generation (pipeline)
For each (station, year), generate `rotationWeeks` (default 4) full weeks, Monday 00:00 → Sunday 24:00 in station-agnostic local time. Seeded PRNG: `seed = hash(stationId, year, weekIndex, catalogVersion)`, so output is reproducible. Starting with the cursor at Monday 00:00:
1. **Pick a program** for the cursor time, loosening the match step by step until a candidate exists:
   1. same weekday + air start within ±30 min of the cursor time
   2. same weekday type (weekday/weekend) + same day part
   3. same day part, any day
   4. any program for this station and year (the loop)
   5. the station's nearest year (if the year has no material)
   
   Within a tier, the PRNG picks among the candidates, skipping anything used in the previous N hours (default 6).
2. **Place it** at the cursor and advance by its duration.
3. **Break:** add 1–3 era-matched commercials/jingles (year ± 2), then a short static entry (~1–2 s; the sound is bundled in the app), then advance.
4. Repeat to the end of the week. The last item is trimmed at Sunday 24:00, and the next week starts cleanly.

Only (station, year) pairs with material are generated. Size estimate: about 1,000 entries per week, so a few hundred KB per file before gzip.

### 9.2 Lookup (clients)
```
nowPlaying(schedule, listenerLocalDateTime) -> (entry, offsetSec, upNext[])
```
- `weekIndex = isoWeek(now) mod rotationWeeks`; `t = seconds since Monday 00:00 local`; binary-search the entry that covers `t`; seek to `t - entry.startSec`.
- Mirrors the listener's local clock: same station, year and time zone means the same moment for everyone.
- **Failure handling:** if an audio URL fails, skip to the next entry and report the bad URL (feeds the link checker).
- **Stale schedules:** if the catalog version changed, keep playing the cached schedule until the current item ends, then switch.
- Later API equivalent: `GET /stations/{id}/schedule?year=1968&at=<ISO time>` returns the current entry + up next.

**Alarm clock radio:** schedules a wake time; at the wake time the app tunes in live mode to the chosen station and year. *(Built on AlarmKit (iOS 26). Open question: can an alarm start our own streamed audio directly, or must the user tap through first? Needs a spike early on.)*

## 10. Testing strategy
- **Scheduler (highest value, pipeline, Vitest):** unit tests with a fixture catalog: determinism (same inputs, same schedule), tier loosening, no repeats inside the window, breaks inserted correctly, week boundaries, sparse and empty years. Plus property tests (fast-check): no gaps or overlaps, every entry references an approved broadcast.
- **Lookup conformance:** shared golden vectors in `/shared/fixtures/lookup/*.json` (schedule + local time → expected entry and offset, incl. DST changes and week rollover). iOS (and later Android) must pass them.
- **Catalog:** JSON schema validation in the pipeline and in client tests; decoding tests for every model.
- **Pipeline:** parser unit tests against a corpus of real archive identifiers/titles (e.g. `KYA_San_Francisco_06-05-70`, `kfrc-san-francisco-rick-shaw-1-17-77`) with expected fields; time-check extractor tests over sample transcript snippets ("it's 7:15", "quarter past seven", "twelve minutes before eight") incl. AM/PM inference; publish dry-run tests (schema-valid output, correct diff); `PublishTarget` contract tests; a nightly link checker for audio URLs.
- **Playback:** integration tests with a local test audio server (seek, failure skip, interruptions); manual checklist for lock screen and CarPlay (CarPlay Simulator).
- **UI:** a few XCUITest smoke flows (tune dial, change year, favorite, open library item); snapshot tests for the dial.

## 10a. Repo and CI
Monorepo:
```
/ios        Xcode project (app + CarPlay), Swift packages per module
/android    (later)
/pipeline   TypeScript: archive ingest, parser, scheduler, review UI, publish
/shared     JSON schemas for catalog/schedules, golden test fixtures
spec.md
```
GitHub Actions: Linux job for `/pipeline` (lint, typecheck, Vitest, schema validation); macOS job for `/ios` (build + unit tests + lookup conformance); a scheduled nightly link check of audio URLs.

## 10b. Public release
**Business model:** free, no ads, with an optional tip jar (consumable in-app purchases). Have the lawyer confirm that tips are compatible with the Internet Archive's noncommercial-use terms.

**Rights plan: legal review gate + talk-heavy content first**
- **Gate:** no public App Store release until a lawyer has reviewed music rights, Internet Archive terms and App Store Guideline 5.2.3. Until then, distribution is personal and TestFlight only.
- **Two catalog profiles,** chosen at publish time:
  - `personal`: every approved Broadcast.
  - `public`: only `musicContent` ∈ {`none`, `telescoped`} (news, special events, jingles, commercials, telescoped airchecks), plus anything the lawyer clears.
  
  The review UI shows how each profile affects coverage, since the public profile will be much thinner.
- **Questions for the lawyer:**
  - Does live mode qualify as non-interactive webcasting under the statutory license (SoundExchange for recordings; ASCAP/BMI/SESAC for compositions)?
  - Do "up next" or now-playing details conflict with that license's conditions?
  - What is the status of library (on-demand) mode, which isn't eligible for the statutory license?
  - Does streaming from archive.org (not re-hosting) change anything?
  - Do tips count as commercial use?
- **App Review prep:** Guideline 5.2.3 rejections that ask for "documentary evidence" of rights are common for radio/streaming apps. Prepare a review note explaining the content source and attribution, plus whatever documentation the legal review produces. Precedent: other Internet Archive client apps are on the App Store.
- **Attribution:** every now-playing screen links to the archive item page (`sourcePage`) and the uploader. Add a takedown contact and a fast path to drop an item from the catalog (reject in review UI, then publish).

**Accounts:** none. Favorites and settings stay on device; iCloud sync later.

**Analytics:** privacy-friendly anonymous basics (e.g. TelemetryDeck): app opens, station/year tuned, listen duration buckets, library plays, playback errors (incl. dead URLs). No user IDs, no tracking, no third-party ads, so the App Store privacy label stays "Data Not Linked to You". Crash reports via Xcode Organizer.

## 10c. Build plan
**Pace:** a few hours a week, so milestones stay small and each one ends with something that runs. Effort estimates are rough focused hours, not calendar dates.
**Order:** iOS first against a hand-made catalog; the pipeline comes after the first TestFlight build.

### M0 · Setup + spikes (~10–15 h)
Monorepo skeleton (§10a), Xcode project (iOS 26), GitHub Actions running an empty test suite. Then four throwaway spikes, each answering one question, with results written into this spec:
1. **Seeking into archive.org streams:** ✓ DONE. 206 range requests confirmed on all tested files; time-to-audio 1.5–4.0 s. See §12 spike results.
2. **Tuning audio feel:** ✓ DONE. Smooth at 2–4 streams, no thermal issues; linear volume curve. See §12 spike results.
3. **AlarmKit + streamed audio:** ✓ DONE. See §12 spike results.
4. **Whisper time-check accuracy:** ✓ DONE. See §12 spike results.

### M1 · Hand-made catalog + minimal scheduler (~8–12 h)
- Hand-write `catalog.json` with ~20–40 real broadcasts: KYA, WABC, a few jingles/commercials, and the "60s/70s Top 40" channel.
- `/shared` JSON schemas for the catalog and schedules.
- A minimal TypeScript schedule generator (§9.1) with its core tests. This later becomes the pipeline's scheduler, so live mode is real from the start.
- Golden lookup fixtures (§10).

### M2 · Live dial on iPhone (~25–35 h)
- ✓ **M2.1 DONE:** Catalog loading (bundled JSON behind `CatalogRepository`), schedule lookup, live playback with seek-to-offset.
- ✓ **M2.2 DONE:** `NowPlayingResolver`, schedule-driven seek, `BundledScheduleRepository` with `Bundle.module` resources.
- ✓ **M2.3 DONE:** Radio tab: year strip, tuning scale, needle, tune knob, seek buttons (with three-phase static crossfade), ON/OFF power button, now-playing info, session persistence, prev/next disabled when one station.
- ✓ **M2 UI (ongoing):** LCD display panel (physical sage-green bezel, fixed palette, stable height across power states); fixed continuous frequency scale dial (FM 88–108 MHz / AM 520–1700 kHz) with red bar at real station frequency, tap-to-tune; band filter button cycles FM ↔ AM only.
- ✓ **Main controls bar (Figma 2003:7):** VOLUME knob (interactive drag, 0–1 range, persists); PLAY button (on/off visual state, always tappable); prev/next; RANDOM (cross-year, auto-switches year and band); SCAN (dedicated toggle button, fills with accent color when active).
- ✓ **Scan mode:** AM → FM within each year, year-by-year; 10 s dwell (user-configurable); cancellable via SCAN button.
- ✓ **Preset buttons (Figma 2003:8):** 6 slots; hold 2 s to save (blinks 3×); tap to recall; hold 2 s when radio off to erase; per-preset year accent color; radio-off tap = no-op.
- ✓ **Preset persistence:** saved to `UserDefaults` as `stationId:year`; restored on launch.
- ✓ **Typography (§4d):** DIN Alternate Bold for faceplate labels and section headers; SF Monospaced for LCD and dial numerals.
- ✓ **Dimensional rendering (§4d):** year number glows in decade accent color; red needle has bloom shadow; glass panels have specular highlight along top edge.
- ✓ **Lock screen / remote commands:** `MPNowPlayingInfoCenter` populated on every tune (title, artist, album, live stream flag); `MPRemoteCommandCenter` wired for play/pause/toggle/next/previous; seek/skip commands disabled.
- ☐ Haptics (detent click per station).
- ✓ **Tests — lookup conformance:** 10 tests covering golden fixture probes, empty schedules, week rotation, `upNext` slicing, and broadcast lookup. All passing.
- ☐ **Tests — playback integration** *(future):* integration tests with a local HTTP test server: seek, failure skip, interruption handling. Requires test server scaffolding.
- ☐ **Tests — dial snapshot** *(future):* XCTest snapshot tests for `DialView` / `YearStripView`. Lower priority until design is fully locked.

### M3 · CarPlay → TestFlight #1 (~10–15 h)
- Apply for the CarPlay audio entitlement early (start the request during M0, since approval can take a while).
- Favorites (minimal: presets + stations, needed for the CarPlay Favorites tab), CarPlay tabs, Now Playing template.
- **TestFlight #1 (personal):** dial + CarPlay, with the hand-made catalog bundled.

### M4 · Pipeline: ingest, parse, review (~25–35 h)
- Targeted Internet Archive discovery for the seed stations, metadata fetch, parser + tests, SQLite draft store.
- Review UI: queue, item view with audio preview, bulk actions, coverage view.

### M5 · Time of day + publishing (~15–25 h)
- whisper.cpp time-check extraction (scope set by spike 4).
- Publish button: dry-run diff, schema validation, schedule generation, `GitHubPagesTarget`, `personal`/`public` profiles.
- App switches from the bundled catalog to the published catalog (manifest + cache). Nightly link check in CI.

### M6 · Rest of v1 → TestFlight #2 (~30–40 h)
- Library tab, full Now Playing, Favorites tab polish, Settings (alarm per spike 3, sleep timer, static volume, tip jar, analytics, about), 3-step intro, accessibility pass, app icon.
- **TestFlight #2:** full v1 feature set, personal catalog.

### M7 · Public release track (time depends on legal review)
- Legal review (§10b) → decide the public catalog profile.
- App Review notes and documentation, privacy label, App Store listing and screenshots.
- Submit.

### Later
- API backend (§7.2) and move to S3 + CloudFront.
- Broad-crawl ingest, iCloud sync for favorites.
- Android (native Kotlin) against the same catalog and schedules.

**Total to TestFlight #1:** about 55–75 h (M0–M3). **To full v1 on TestFlight:** about 125–175 h (M0–M6).

## 11. Risks
- **Music rights:** airchecks contain copyrighted songs, and since 2018 even pre-1972 recordings carry federal digital performance rights. Mitigated by the legal review gate and the `public` catalog profile (§10b).
- **App Review (5.2.3):** possible rejection or long back-and-forth over third-party streaming rights.
- **Archive availability:** source files can move or disappear; the catalog pipeline should check links.
- **Alarm reliability on iOS:** AlarmKit requires Apple-approved entitlement (gated, like CarPlay Audio). Near-term design uses `UNUserNotificationCenter`; alarm auto-starts audio only after user taps the notification. Apply for AlarmKit access when available.
- **Sparse coverage:** few airchecks exist for any given station, day and time, so the loop fallback will carry much of live mode.

## 12. Open questions
- Settings marked *(Assumed)* in §4b.
- Art direction: pick the specific wide technical sans; tune the amber values.
- Legal review outcomes (§10b).
- Spike results (§10c M0):
  - **Spike 1 (seek-archive-streams) — DONE.** All four archive.org files returned HTTP 206 (range requests supported). Time-to-audio from a cold seek: KYA 1967 Part 1 → 2.1 s, 2.6 s; WABC 1978 (20 MB) → 1.5 s; WABC Dan Ingram (67 MB, seek at 14 min) → 4.0 s. Seek with `toleranceBefore: .zero, toleranceAfter: 2s` is fast enough. **Conclusion:** clock-mirrored live-mode seek-to-offset is viable. Prefetch should begin ~2–3 s before the needle settles on a station to cover the worst case. No special proxy or server-side caching is needed.
  - **Spike 2 (tuning-audio-feel) — DONE.** Crossfade is smooth at all tested prefetch counts (2, 3, 4); no thermal issues at 4 streams. Linear volume curve sounds better than sqrt for this use case. **Conclusion:** prefetch up to 4 nearby streams; use linear volume ramp on distance-to-station for the crossfade.
  - **Spike 3 (alarmkit-stream) — DONE.** AlarmKit authorization (`.requestAuthorization()`) succeeds and returns `.authorized`. However, `AlarmManager.shared.schedule()` fails with `Error Domain=com.apple.AlarmKit.Alarm Code=0 "(null)"` — an internal framework error that fires before the documented `AlarmManager.AlarmError.maximumLimitReached` case would. Attempting to add an entitlement (`com.apple.developer.alarm`) was rejected by Xcode provisioning as "not a valid entitlement." **Conclusion:** AlarmKit requires an Apple-approved capability that is not available through the standard developer portal (similar to how CarPlay Audio required gated approval). The alarm clock feature in §9 must be redesigned for the near term: use `UNUserNotificationCenter` to fire a notification at the scheduled time; on tap, the app opens and immediately seeks to the right offset and plays. Apply for AlarmKit access as a follow-up once Apple makes the entitlement requestable. The `alarmUpdates` async sequence for auto-triggering audio on `.alerting` state remains the right long-term design.
  - **Spike 4 (whisper-time-checks) — DONE.** Ran whisper-cli 1.9.6 (base.en model) on the first 5 MB (~5 min) of 10 archive.org airchecks spanning KYA, WABC, CKLW, WCBS-FM, and KMPX (1965–1978). Results: 2 of 10 files had detected time checks (20%). Primary reason for misses: most KYA files begin with 5+ minutes of unbroken music — no DJ speech, nothing for Whisper to find. When DJ speech is present (WABC 1977), transcription accuracy is high: "W.A.B.C. Music time 12 minutes past five o'clock" transcribed verbatim. The regex patterns also missed several additional hits on WABC because DJs say times as words ("five oh five", "eight minutes past five") rather than digits — a systematic gap. **Conclusions:** (1) base.en model is accurate enough on 1970s broadcast-quality tape; small.en would help but isn't required. (2) The critical variable is where in the file DJ time checks occur — sampling only the first 5 min misses files that open with music. (3) The pipeline should sample multiple windows (e.g. 5–10 min intervals) rather than just the top. (4) Patterns must cover word-form times ("five oh five", "X minutes past/to Y"). (5) Manual reviewer confirmation remains necessary — Whisper is a first-pass triage tool, not a sole source of truth. Detection rate with multi-window sampling and improved patterns is estimated at 60–80%.
- Milestones / build plan.
