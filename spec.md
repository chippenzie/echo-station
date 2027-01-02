# EchoStation: Spec (DRAFT v0.22)

> Status: spec complete enough to start M0. Remaining unknowns are listed in §12 and get resolved by the M0 spikes.

## 1. Overview
A native iOS app (with CarPlay) that plays archived radio broadcasts from the 1960s and 1970s.
Listeners either "tune in" to a station as if it were live, or browse and play individual broadcasts on demand.
Android is future work (see `future-work.md`).

## 2. Goals and non-goals
**Goals**
- Feel like real radio: turn the dial, land mid-broadcast, hear DJs, jingles, ads and news.
- Work well in the car through CarPlay.
- Keep infrastructure light: start as a personal project, but design so it can grow into a public app.

**Non-goals (v1)**
- Hosting or uploading our own audio (content comes from public archives).
- Social features.
- Android (future work, see `future-work.md`; the shared parts must stay platform-neutral).

## 3. Users and audience
- Phase 1: personal use and portfolio piece.
- Phase 2: public App Store release. Needs a rights/licensing review first (see Risks).

## 4. v1 feature set
- Live mode dial and library mode (below).
- Presets (six station + year slots), stored on device (iCloud sync later).
- Now-playing details: station, air date, DJ, source attribution.
- Sleep timer. (The alarm-clock radio is deferred; see `future-work.md`.)
- Lock screen and CarPlay controls.
- Deferred features are listed in `future-work.md`.

**UI direction:** a retro tuner dial for live mode (station dial plus year dial, static between stations); clean modern lists for the library and for CarPlay.

## 4a. Listening modes
### 4.1 Live mode (the dial)
- The listener picks a **year** (year dial) and a **station** (station dial). The station dial shows only stations with material for that year.
- The app drops them into whatever is "on air" right now.
- **Clock-mirrored with loop fallback:** at 6:49pm on a Tuesday, the station plays material that aired around a Tuesday evening in that station's era. When the archive has no match for that time slot, it fills from the station's general loop.
- No skipping or seeking within a broadcast in live mode (seek buttons change stations; see §4b).
- **Shared timeline for free:** schedules are precomputed by the pipeline and keyed to the local clock. Everyone tuned to the same station and year in the same time zone hears the same moment, with no streaming server.
- **Breaks are switched off for now (decided Dec 2026):** the schedules still contain jingle/commercial/static entries, but the client skips them. Tuning in during a break plays the *next program from its start*, so every stream you hear is a real aircheck. Stitching ads and jingles back in is deferred (see `future-work.md`).

### 4.2 Library mode (on demand)
- Browse by station, in the Library tab's station browser (§4b).
- Full playback controls: play, pause, seek, skip.

## 4b. Screens (iPhone)
### Navigation
Tab bar: **Radio · Library · Settings**. Presets are set on the Radio tab and reordered or cleared in the Settings tab. There is no mini-player.

**Built so far (CHI-2):** a custom text tab bar (Figma 2003:9); the active tab is underlined in the decade accent color. Audio keeps playing when you switch tabs.

**Built so far (CHI-3):** the Settings tab, with every section below. It has no Figma frame; its styling follows the Radio screen (Figma 2003:2). The sleep timer duration is used by the SLEEP button on the Radio tab.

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
- **Year strip:** swipeable row listing only the years that have program material for at least one station (currently every year from 1965 to 1979). Changing the year rebuilds the scale with that year's stations.
  - **Station-aware underline (decided in M2 UI work):** every non-selected year in which the *currently tuned station* has content is underlined (a 1 pt line in the accent color, offset 3 pt below the numerals). The set updates whenever the station changes, so it reads as "where else can I hear this station".
  - **Year jumps keep your station:** tapping a year stays on the current station if it has content in that year (it plays that year's broadcast); otherwise it falls back to the first station on that year's dial (lowest AM frequency). The CarPlay year drill-down picks a specific station and is unaffected.
- **LCD display panel** (decided in M2 UI work, sits between year strip and dial): a physical sage-green LCD in a dark bezel showing:
  - Band label ("FM 1" / "AM") + "STEREO  •  LOC" when a station is tuned
  - Frequency of the selected station (large monospaced numerals) + unit
  - **Moon + minutes left** (e.g. ☾ 28) in the status row, only while the sleep timer is running. Status only; it is not tappable
  - Station call sign and city
  - "NOW PLAYING" label (always shown; keeps panel height stable across power states)
  - **Air date** + DJ name + animated VU bars when powered and playing (e.g. "May 25, 1968 — Real Don Steele"). The stream title is no longer shown anywhere in the app; see the air-date rule below
  - Loading spinner while stream is buffering; static staircase bars when off
  - Fixed palette independent of decade/year: sage green face `#b1c28a`, dark green text `#263b29`, dark outer bezel `#0a0d0b`
- **Air-date display rule (decided Dec 2026, universal):** wherever the app would show a broadcast's title, it shows the air date instead, formatted to the precision we actually know (`Broadcast.displayLabel` in the `Catalog` package): `exact` → "September 22, 1967"; `month` → "February 1968"; `year` → "1973"; `unknown` or missing date → falls back to the title. Applies to the LCD, `NowPlayingInfoView` and the lock-screen title. Month names follow the device language.
- **Band filter button:** toggles between FM and AM only. FM shows the 88–108 MHz scale; AM shows the 520–1700 kHz scale.
- **Tuning scale (decided in M2 UI work):** a fixed, non-scrolling frequency scale showing the entire active band (FM: 88–108 MHz; AM: 520–1700 kHz). A red vertical bar moves along the scale to mark the selected station's real frequency position. Station positions are shown as subtle accent-colored ticks on the rail. Tapping anywhere on the scale tunes to the nearest station.
- **Tuning feel:** tapping the scale or pressing prev/next snaps to the nearest station; the red bar animates to the new position with a spring transition. Every change of station fires a rigid haptic "detent" click (intensity 0.7).
- **Seek buttons (◀◀ / ▶▶)** on either side of the knob jump to the previous/next station on the scale for the current year, like seek on a car radio:
  - **Three-phase crossfade** (decided in M2.3): Phase 1 (~0.25 s) fades the current station to silence while static noise fades in simultaneously; the outgoing stream is then cancelled (not merely paused) so a slow-loading stream can never start playing after the user has moved on. Phase 2 holds static while the new stream loads and seeks to the right offset (typically 1.5–4 s on archive.org). Phase 3 (~0.3 s) fades the new station in while static fades out. Static is generated locally (white noise, not streamed), so it plays instantly. Only one stream is ever playing at a time; rapid station changes are handled by a generation counter that cancels superseded load operations immediately.
  - **TODO (loading timeout):** archive.org streams occasionally stall indefinitely during Phase 2 — the stream never fires its `.readyToPlay` callback and the 10-second timeout is the only escape. This should be addressed with a shorter per-attempt timeout, retry logic, and/or a progress indicator so the user knows the stream is loading.
  - ◀◀ steps toward the low end of the dial and ▶▶ toward the high end (AM ascending by frequency, then FM ascending).
  - **On-screen buttons stop at the ends of the dial:** ◀◀ is disabled on the first station and ▶▶ on the last (so both are disabled when a year has one station). They do not wrap. *(Changed from the earlier "wraps around" design.)*
  - **Wrapping still exists elsewhere:** the lock-screen/headphone/CarPlay next/previous commands and the auto-advance when a stream finishes call the same view-model step, which wraps modulo the station count.
  - **Same behaviour everywhere:** next/previous on the lock screen, headphones and CarPlay step through stations in the current year, exactly like the on-screen buttons (`MPRemoteCommandCenter` next/previous track).
  - VoiceOver: "Next station" / "Previous station", announcing the station name on arrival.
- **Main controls bar (Figma 2003:7, implemented in M2):** a physical-style controls section below the dial containing:
  - **VOLUME knob** (left): interactive drag gesture — drag up to increase, down to decrease; rotates 0°–270°; range 0.0–1.0, persists across station changes. It scales **both** the station stream and the between-station static (the static's loudness = crossfade envelope × master volume).
  - **PLAY button** (center): toggles power. Visually dims when off (matching the disabled prev/next style) but remains tappable at all times.
  - **Prev/next buttons**: previous/next station.
  - **RANDOM button**: tunes to a random station from the full catalog across all years; automatically switches the year strip and band filter to match the selected station.
  - **SLEEP button** (below RANDOM and SCAN, as wide as both): labeled with the duration from Settings, e.g. "SLEEP 30 MIN". Tap to start the sleep timer, tap again to stop it; uses the PLAY button's lit colors while running. Medium haptic on each tap. Dimmed and disabled while the radio is off.
  - **SCAN button**: activates scan mode (see below); button uses the PLAY button's lit colors while scanning.
- **Scan mode (implemented in M2 via dedicated SCAN button):** when SCAN is active, the app steps through stations automatically — AM stations in ascending frequency order, then FM stations in ascending frequency order, within each year; then advances to the next year. Each station plays for a user-configurable dwell time (default 10 s). Pressing SCAN again stops scanning and stays on the current station. Years with no AM or FM stations are skipped.
- **Preset buttons (Figma 2003:8, implemented in M2):** a row of 6 numbered buttons below the main controls. Each button saves a station + year pair.
  - **Save:** hold a button for 2 seconds while the radio is on. The pilot light blinks 3 times to confirm. The button border and pilot light take on the accent color of the saved station's year (not the currently browsed year).
  - **Recall:** tap a saved button while the radio is on. If already tuned to that station and year, tap is a no-op; the same station in another year switches years.
  - **Erase:** hold a button for 2 seconds while the radio is off. The pilot light blinks 3 times to confirm erasure.
  - **Press feedback:** the accent border dims to the standard divider color while a finger is held down on a saved button, returning on lift.
  - **Radio off:** tapping a preset while off is a no-op.
  - Presets persist across launches (`UserDefaults`, stored as `stationId:year`). If a catalog update removes a preset's station or year, its slot shows as empty.
  - **Haptics:** a light "blip" on touch-down (intensity 0.6), a selection tick on recall, and a success notification on save/erase.
- **ON/OFF power button** (decided in M2.3): a physical-style button labeled "ON" or "OFF" (like a vintage receiver). Pressing OFF cancels and releases any active or loading stream — not just pauses — so no background stream can start playing while the radio is off. Pressing ON re-tunes from scratch to the correct clock position; if the same broadcast is still on air it seeks into it, otherwise it loads a fresh stream. The dial and station info dim to 30% opacity while off. The LCD panel stays the same size in both states — "NOW PLAYING" always shows, stream content goes blank when off — to prevent layout shifts.
- **Station info** under the dial: call sign, city, year, DJ and day part, when known. Tapping it opens Now Playing.
- **Session persistence** (decided in M2.3): the app saves the last-tuned station (by ID, not list position) and year to device storage on every tune. On next launch it restores the same station and year and seeks into the right offset, so the radio picks up close to where you left off.

### Launch and splash
- **Launch screen:** a solid background that follows the system appearance (white in light mode, black in dark), set by `UILaunchScreen` → `SplashBackground`, so there is no flash between launch and splash.
- **Splash (in-app, `SplashView`):** the matching light or dark app icon (`SplashIcon`, 220 pt) centered horizontally and a little above the vertical center, with "LOADING" below it and a red dot that blinks on and off every second. It stays until the catalog has loaded (or failed) and has been shown for at least 1.5 s, then fades out over 0.3 s.
- **First launch** (nothing saved) starts on the first station of the earliest year, on that station's band, so a fresh install never shows an empty dial.

### Now Playing (full screen, opened from station info)
- Station artwork/logo, call sign, city, frequency.
- Air date (shown with its precision, e.g. "Summer 1968" when only approximate) and DJ.
- **Source:** "From the Internet Archive". The link to the archive.org page lives on each stream in the Library tab, not here.
- Controls: live mode shows play/stop and previous/next station (no seeking within a broadcast), plus a favorite toggle; library mode adds scrubber, ±15 s and next part.
- No "up next" or context notes in v1. The schedule lookup still returns what's next, but only so the app can prefetch it.

### Library tab
Two sections, top to bottom:
- **Now Playing:** the stream currently playing, as one station row under a "Now Playing" header. The section is hidden while the radio is off.
- **Station browser:** a wizard with several ways to browse, one step at a time. Now Playing stays on top at every step, the step's title is the back button, and the browser keeps its place when you switch tabs.
  - **Search:** a field at the top of the browser's first step. Typing replaces the browse options with matching stations, one row for each year, sorted by station name and then year. Every word has to match the start of a word in the station's name or city, or the year ("1970", "197" or "70"), so "new york 1970" narrows to one city and year. Clearing the field brings the options back.
  - **By Year:** lists every year with content and how many stations it has. Choosing a year lists that year's stations, sorted alphabetically by the name shown.
  - **By City:** lists every city with content and how many stations it has, alphabetically. Choosing a city lists its stations, one row for each year, sorted by year and then station name. A station that served two cities is listed under both (CKLW: Windsor, ON and Detroit, MI).
  - **By Station:** lists every station with content, alphabetically by the name shown, and how many years it has. Choosing a station lists its years, oldest first.

**Station row:** a station looks the same everywhere in the Library tab. The row shows the year (in its decade's accent color), the station and its location. In the browser, the row also has a **Listen** button, which tunes the radio to that station and year (turning it on if it is off, and stopping scan) without leaving the Library tab. It is live tuning, as on the dial: where a station has several recordings for the year, the clock decides which one plays. The button is lit and reads "Playing" for the current station.

Tapping the row opens a dropdown with these details, repeated for each recording the station has that year (Now Playing shows only the one on air):
- **Original Air Date:** shown at the precision we know, e.g. "December 22, 1965", "February 1968" or "1973". Left out if the recording is undated.
- **File name:** the name of the audio file on archive.org.
- **View on archive.org:** opens the stream's Internet Archive item page (`sourcePage`).
- **Report:** opens the "Report a stream" modal. This is the way for listeners and rights holders to raise a copyright concern.

The Now Playing dropdown closes when the stream changes.

**Report a stream (modal):** shows the stream's name, a reason dropdown (Copyright Issue, Dead Stream, Other; required), an optional comments box, and Cancel and Send buttons. Send opens the iOS mail sheet with an email to chip.harlan+echostation@gmail.com already filled in with the stream's details, the reason and the comments; the listener confirms the send there. The app has no server, so it cannot send the email by itself. Without Apple Mail it opens the default mail app, and with no mail app it offers to copy the report. The modal stays on the same stream if the radio changes station.

The dropdown closes when the stream changes.

### First launch
A 3-step intro (skippable), then the dial:
1. "Tune into the past": the dial; turn it to find stations.
2. The year strip: pick any year from 1960–1979.
3. The library: browse and replay individual broadcasts.

The intro ends on the dial, tuned to a default preset (e.g. WABC 1968) with play ready.

### Settings tab
- **Presets:**
  - The six preset slots (station + year, e.g. "KYA 1968"), each showing what is currently saved in it, or empty if nothing is.
  - Reorder by drag; the new order is saved as soon as the drag finishes.
  - Each preset can be cleared. Presets are not set here; that happens on the Radio tab.
  - Presets also appear as one-tap buttons in CarPlay.
- **Sleep timer:** a duration setting with options 15 / 30 / 45 / 60 / 90 min (default 30). Tapping the SLEEP button on the Radio tab starts the timer with this duration; tapping it again while the timer is running stops the timer. Changing the duration in Settings applies the next time the timer starts. Audio fades out over the final minute, then the radio turns off (which also stops scan). Turning the radio off stops the timer. The timer is only started manually; it does not start on its own when the app is backgrounded.
- **Scan time:** how long scan stays on a station before moving to the next. Options: 10 sec / 30 sec / 1 min / 5 min / 10 min / 30 min (default 10 sec). A change during a scan applies to the station that is playing.
- **Support:** two external links.
  - **Support archive.org:** opens the Internet Archive's [donation page](https://archive.org/donate).
  - **Support EchoStation:** opens [buymeacoffee.com/chippenzie](https://buymeacoffee.com/chippenzie).
- **About:** a one-line description of the app, Internet Archive attribution, takedown contact, app icon design credit (Sadie Harlan), catalog version. The takedown contact tells rights holders to find the recording in the Library tab, open its details and tap **Report** (reason: Copyright Issue). That is the only way to report; no contact email is shown. The catalog version and the app version and build number shown here are generated automatically (from the installed catalog and the app's build settings), never typed in by hand or updated by someone at release time.

## 4c. CarPlay
Built from CarPlay audio templates (`CPTabBarTemplate`, `CPListTemplate`, `CPNowPlayingTemplate`). Live radio only; no library in the car. The CarPlay scene shares the phone's `RadioViewModel.shared`, so tuning, volume and the crossfade behave identically.

**Implemented (M3):**
- **Radio tab:** every station with material in the current year (header shows the year); the playing station is marked; tap to tune.
- **Presets tab:** the six preset slots ("Preset 3 · KYA 1968", or "Empty"); tap to recall.
- **Years tab:** list of years with material → tap a year to push that year's station list → tap a station to set the year and tune it.
- **Now Playing:** the standard template; the up-next and album/artist buttons are disabled. Next/previous step through stations in the current year, matching the phone (they wrap).
- All three tabs rebuild when the station, year, power, presets, load state or available years change (`withObservationTracking` re-armed after every change; the tracking block must read every property the lists depend on, or tabs go stale).

**Planned, not built:** see `future-work.md`.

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

**Beyond the Radio tab: accents everywhere.** Library and Settings use standard iOS layouts and controls, but take on the palette:
- the current decade's backlight color as the app tint
- silver and charcoal surfaces in light mode; the dial glass color as the dark-mode background
- receiver-style lettering for section headers

**Light and dark mode:** the dial window is always dark glass. The faceplate is silver in light mode and graphite (`#2A2A28`) in dark mode.

**Accessibility:** both backlight colors must keep 4.5:1 contrast for text on the dark glass. Reduce Motion disables the glow animation and needle inertia. All controls get VoiceOver labels; the tuning scale is adjustable with VoiceOver swipe up/down to step between stations. Dynamic Type applies everywhere except the dial graphics.

**App icon (done):** a single 1024×1024 PNG with no alpha channel, in a light and a dark appearance variant, in `ios/Sources/EchoStation/Assets.xcassets/AppIcon.appiconset` (`ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`). Source art lives in `/icons` (`echo.png`, `echodark.png`); the asset-catalog copies are resized and flattened. A tinted variant is optional and not done.

## 5. Content
### 5.1 Seed content (from a survey of the Internet Archive, Dec 2026)
A search for audio matching "aircheck" with dates 1960–1979 returned about 1,160 items. In the 200 most-downloaded, the stations with the most material were KYA San Francisco (37 items, 1967–79), KMPX San Francisco (12), WABC New York (10, 1962–78), XERB (9), KSAN (9), KHJ Los Angeles (8), WCBS, KMET, KFRC, WNEW and WRKO. Many more items exist without date metadata.

**Recommended first slice:**
- **KYA San Francisco**: the deepest dated run, a good stress test for the year dial and clock-mirrored matching.
- **WABC New York**: iconic Top 40 station spanning both decades.
- A pool of era jingles and commercials (PAMS jingles etc.) for breaks.

### 5.2 Scope
- **Source:** public archives only (e.g. Internet Archive airchecks and collections). Audio streams from the source; we store metadata only.
- **In scope:** music radio airchecks, news and special events, vintage commercials and jingles.
- **Out of scope (v1):** old-time radio dramas.
- **Stations:** real stations only, built from their airchecks (e.g. WABC New York, 1968).
- Commercials and jingles are meant to fill breaks between programs in live mode (see §9). **Currently disabled in the client** (§4.1); the clips stay in the catalog and still appear in the generated schedules.

### 5.3 Current catalog (hand-made, bundled; Dec 2026)
`shared/catalog/catalog.json` (copied into the `Catalog` package) is the source of truth: **19 stations, 143 broadcasts**. Every audio URL was checked with a range request (HTTP 206), and every duration comes from the archive's file metadata.

| | |
|---|---|
| AM stations (12) | WQAM 560, KFRC 610, WRKO 680, WABC 770, CKLW 800, WLS 890, KHJ 930, WIBG 990, WCFL 1000, CHUM 1050, XERB 1090, KYA 1260 (kHz) |
| FM stations (7) | KMET 94.7, KSAN 94.9, WOR-FM 98.7, WCBS-FM 101.1, WNEW-FM 102.7, WBCN 104.1, KMPX 106.9 (MHz) |
| Program broadcasts | 112 airchecks, dated 1965–1979 (the catalog has no `news` or `special_event` items yet) |
| Break clips | 18 commercials and 13 jingles, each a short single-file clip |

**Catalog version:** `YYYYMMDD##`, stored as an integer: the date of the update, then a count that starts at `01` each day (`2026122701`, then `2026122702` for a second update on the same day). Versions only go up. **Every change to `catalog.json` gets a new version.** After editing `shared/catalog/catalog.json`, run `pnpm update-catalog` in `pipeline/`; never edit the version by hand. The command:
1. sets the next version if the content changed (running it again without edits changes nothing), and records the version with a hash of the content in `shared/catalog/catalog.lock.json`
2. regenerates `shared/schedules/`; only the schedules whose own recordings or break clips changed come out different (§9.1)
3. copies the catalog and schedules into the iOS packages. The app's schedules are compressed (raw DEFLATE, `kya-1967.json.deflate`), because they shrink to about a twentieth of the size; the ones in `shared/schedules/` stay readable

The pipeline tests, which also run in CI, fail if the catalog changed without a new version, or if the schedules or the app's copies are out of date. Settings → About reads the version from the installed catalog, so it always shows the current one.

- KMET (12 broadcasts, 6 years) and KYA (11 broadcasts, 6 years) are the deepest stations; most other station-years have a single broadcast, so "live" mode on those mostly loops one recording.
- Frequency strings are "1260 kHz" / "106.9 MHz"; the band (AM/FM) is derived from the unit.
- **Break-clip rule:** a break spot plays an *entire* archive file, so break items must be short single-file clips (vintage commercial/promo reels were cut down to individual spots; jingle packs are instrumental). Generic spots are tagged to all stations; a few are station-specific (WRKO, KHJ). The scheduler picks break spots from within ±2 years of the schedule year and needs `airDate` set on them.
- **Rights notes:** several 1960s spots use modern brand names (Coca-Cola, Buick, Rambler); the Ronco clips are audio from a TV broadcast. Check these against App Review before any public release.
- **Coverage gaps checked:** WJMK (Chicago, 104.3) has nothing on archive.org from 1960–79; its material starts in 1985 (a "Chicago Radio Reunion" with ex-WLS/WCFL personalities) and the rest is 1990s–2010s oldies.

## 6. Platforms
- iOS first, native (Swift/SwiftUI), **minimum iOS 26**, with CarPlay audio app support.
- **iPhone only** (`TARGETED_DEVICE_FAMILY = 1`; there is no iPad layout, and an iPad target would force all four orientations for App Store Connect). On an iPad it runs in compatibility mode.
- **iPhone is portrait-only** (`UISupportedInterfaceOrientations` in `Info.plist`). Landscape is deferred (see `future-work.md`).
- Android is future work (see `future-work.md`). Scheduling happens in the pipeline (later the API), so clients only look up precomputed schedules and both platforms behave identically by construction.

## 7. Architecture
### 7.1 v1: static catalog, no server
- **Catalog pipeline (TypeScript/Node):** queries Internet Archive metadata (advanced search + item metadata APIs), auto-parses station, air date and time of day from identifiers, titles and descriptions, and writes draft entries to a local store (SQLite).
- **Review tool (small local web UI):** served by the pipeline (e.g. Vite + React front end on a local Node server). Table of draft entries with inline audio preview; fix station, date, time and type, then approve or reject. A `publish` command exports approved entries to the catalog JSON. TypeScript types for the catalog are shared with the future API.
- **Hosting:** GitHub Pages for now (publish = push to a `gh-pages` branch or a separate data repo); planned move to AWS S3 + CloudFront. Publishing goes through a `PublishTarget` interface (`GitHubPagesTarget`, later `S3Target`), and clients read one configurable base URL, so the move is a config change.
- **Published catalog:** versioned JSON files (e.g. `catalog/v2026122701/stations.json`, `broadcasts.json`, plus a `manifest.json` that points to the current version).
- **Scheduler (in the pipeline):** after publishing the catalog, the pipeline generates live schedules (see §9) and publishes them alongside it.
- **Clients:** fetch the manifest on launch, download the catalog when the version changes, fetch schedules for the station/year being played (cached), and look up what's on now. No scheduling logic on device.
- **Audio:** always streamed straight from the archive's URLs. We never host, proxy or transcode audio. *(Spike 1 confirmed: archive.org returns HTTP 206 Partial Content on all tested files, so `AVPlayer` can seek to any byte offset directly. Time-to-audio from a cold seek is 1.5–4.0 s. No proxy or server-side caching is needed.)*

### 7.2 API backend (deferred)
- The move to an API backend is future work (see `future-work.md`).
- **Design rule for v1:** clients reach the catalog only through a `CatalogRepository` interface, and the JSON uses the same shapes the API will return. Moving from the CDN to the API then changes one implementation, not the app.

### 7.3 iOS client (proposed)
- Swift + SwiftUI, AVFoundation (`AVPlayer`/`AVQueuePlayer`) for streaming, `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter` for the lock screen.
- CarPlay via the CarPlay audio app templates (`CPListTemplate`, `CPNowPlayingTemplate`).
- Local persistence for the cached catalog and favorites (SwiftData).
- Station lists come from `StationIndex`, built once when the catalog loads, so screens never go through the whole catalog.
- Modules: `Catalog` (repository + cache, incl. schedules), `NowPlayingResolver` (schedule lookup), `Playback`, `UI`, `CarPlay`.

**Implemented in M2 (Swift package decisions):**
- Catalog JSON and schedule JSON files are embedded directly inside Swift packages as `Bundle.module` resources (not `Bundle.main`), avoiding the need to wire files through the Xcode project. `Catalog` package owns `catalog.json`; `NowPlayingResolver` package owns the per-station-year schedule files.
- Station sorting on the dial: AM stations ordered by ascending frequency → FM stations ordered by ascending frequency.
- Static noise for the tuning crossfade is generated on-device by `AVAudioEngine` + `AVAudioSourceNode` (white noise, amplitude ±0.12). No audio file is needed; it plays instantly at the start of a station switch.
- `PlaybackController` exposes a `volume: Float` property and an `onPlaying` one-shot callback, used by the ViewModel to coordinate the three-phase crossfade without external state.
- Session persistence uses `UserDefaults` keyed on station ID and year (not array index, which can shift if the catalog changes).
- `RadioViewModel.shared` is one `@Observable`, `@MainActor` singleton used by both the phone UI and CarPlay. `load()` is idempotent (guarded by a `loadStarted` flag) so either scene can call it first.
- **Static volume model:** `StaticNoisePlayer` has a `volume` (the crossfade envelope) and a `masterVolume` (the user's dial); the output level is their product, so the static follows the volume knob.
- **Air-date formatting** lives in the `Catalog` package (`Broadcast.airDateDisplay` / `displayLabel`, UTC Gregorian `DateFormatter`, localized month names) with 5 unit tests, so the phone, lock screen and CarPlay can share it.
- **Resolver break handling:** `NowPlayingResolver(schedule:catalog:includeBreaks:)` defaults to `includeBreaks: false` (see §9.2). Pass `true` for the raw schedule.
- **Privacy manifest:** `PrivacyInfo.xcprivacy` is bundled: no tracking, no tracking domains, no collected data types, and the `UserDefaults` required-reason API declared with reason `CA92.1`. Update it if any new tracked API or data collection is added.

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
| kind | enum | always `historical` for now; the format also allows `curated` (a mix from several stations), which nothing uses |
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
| stationIds | [string] | the stations it belongs to; ads and jingles can belong to many |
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
| featured | bool | not shown in the app; the Library tab has no Featured section |
| musicContent | enum | `none` (talk/news/ads), `telescoped` (songs cut), `full` (complete songs). Set in review. |
| reviewStatus | enum | `approved` only appears in the published catalog |

**Schedule** (one per station + year, published as `schedules/{stationId}/{year}.json`)
| field | type | notes |
|---|---|---|
| stationId, year | | |
| catalogVersion | int | `YYYYMMDD##`, the catalog version in which this schedule last changed (§5.3); older than the catalog's own version if later updates didn't affect it |
| rotationWeeks | int | e.g. 4: week to use = ISO week number mod 4 |
| weeks | [[ScheduleEntry]] | each week covers Mon 00:00 → Sun 24:00 local |

**ScheduleEntry**: `startSec` (seconds from Monday 00:00), `broadcastId`, `kind` (`program`, `break_spot`, `static`), `durationSec`.

**CatalogManifest**: `version` (the catalog version, `YYYYMMDD##`), `generatedAt`, file URLs and checksums for the catalog and each schedule file.

**On-device only:** `Favorite { stationId | broadcastId, addedAt }`, `PlaybackPosition { broadcastId, positionSec }` (library mode resume).

## 9. Scheduling algorithm (live mode)
Scheduling runs **in the pipeline** (TypeScript), not on device. It moves to the API later with the same code.

### 9.1 Generation (pipeline)
For each (station, year), generate `rotationWeeks` (default 4) full weeks, Monday 00:00 → Sunday 24:00 in station-agnostic local time. Seeded PRNG: `seed = hash(stationId, year, weekIndex)`, so output is reproducible. The catalog version is left out on purpose: an update only reshuffles the schedules whose own recordings or break clips changed, and what's on elsewhere stays put. Break clips tagged to every station can still affect many schedules at once. Starting with the cursor at Monday 00:00:
1. **Pick a program** for the cursor time, loosening the match step by step until a candidate exists:
   1. same weekday + air start within ±30 min of the cursor time
   2. same weekday type (weekday/weekend) + same day part
   3. same day part, any day
   4. any program for this station and year (the loop)
   5. the station's nearest year (if the year has no material)
   
   Within a tier, the PRNG picks among the candidates, skipping anything used in the previous N hours (default 6).
2. **Place it** at the cursor and advance by its duration.
3. **Break:** add 1–3 era-matched commercials/jingles (year ± 2), then a short static entry (~1–2 s; the sound is bundled in the app), then advance. *(The generator still emits these entries and the golden fixtures include them; the client currently ignores them, see §9.2.)*
4. Repeat to the end of the week. The last item is trimmed at Sunday 24:00, and the next week starts cleanly.

Only (station, year) pairs with material are generated. Size estimate: about 1,000 entries per week, so a few hundred KB per file before gzip. Files are written with one line per entry, so they can be read in an editor and diffs show which entries changed.

### 9.2 Lookup (clients)
```
nowPlaying(schedule, listenerLocalDateTime) -> (entry, offsetSec, upNext[])
```
- `weekIndex = isoWeek(now) mod rotationWeeks`; `t = seconds since Monday 00:00 local`; binary-search the entry that covers `t`; seek to `t - entry.startSec`.
- Mirrors the listener's local clock: same station, year and time zone means the same moment for everyone.
- **Break skipping (current client behavior):** if `t` lands in a `break_spot` or `static` entry, the resolver returns the *next `program` entry* with `offsetSec = 0` (wrapping to the week's first program if none follows). `upNext` is computed from that program. Programs already in progress are unaffected, so the "same moment for everyone" property holds for program time; only break time is collapsed. `includeBreaks: true` restores the raw behavior. **Why:** break clips are short; when one finished, the player's end-of-stream handler advanced to the next *station*, and the new tune could land on another break, so the dial ping-ponged between stations. Re-enabling breaks requires making that handler advance to the next *schedule entry on the same station* instead.
- **Failure handling:** if an audio URL fails, skip to the next entry. Listeners can report a stream as broken from the Library tab (§4b).
- **Stale schedules:** if a schedule's `catalogVersion` changed, keep playing the cached schedule until the current item ends, then switch.
- Later API equivalent: `GET /stations/{id}/schedule?year=1968&at=<ISO time>` returns the current entry + up next.

**Alarm clock radio:** deferred to future work (see `future-work.md`). AlarmKit scheduling failed in spike 3 (§12).

## 10. Testing strategy
- **Scheduler (highest value, pipeline, Vitest):** unit tests with a fixture catalog: determinism (same inputs, same schedule), tier loosening, no repeats inside the window, breaks inserted correctly, week boundaries, sparse and empty years. Plus property tests (fast-check): no gaps or overlaps, every entry references an approved broadcast.
- **Lookup conformance:** shared golden vectors in `/shared/fixtures/lookup/*.json` (schedule + local time → expected entry and offset, incl. DST changes and week rollover). iOS (and later Android) must pass them. Each file holds its own schedule, so catalog updates don't change the expected results.
- **Catalog:** JSON schema validation in the pipeline and in client tests; decoding tests for every model.
- **Pipeline:** parser unit tests against a corpus of real archive identifiers/titles (e.g. `KYA_San_Francisco_06-05-70`, `kfrc-san-francisco-rick-shaw-1-17-77`) with expected fields; time-check extractor tests over sample transcript snippets ("it's 7:15", "quarter past seven", "twelve minutes before eight") incl. AM/PM inference; publish dry-run tests (schema-valid output, correct diff); `PublishTarget` contract tests; a nightly link checker for audio URLs.
- **Playback:** integration tests with a local test audio server (seek, failure skip, interruptions); manual checklist for lock screen and CarPlay (CarPlay Simulator).
- **UI:** a few XCUITest smoke flows (tune dial, change year, favorite, open library item); snapshot tests for the dial.
- **Catalog size:** `CatalogPerformanceTests` (UI package) times the app's work with the bundled station lists at today's size and at 10 and 50 times that, and prints a table. It fails if, with 10 times the stations, a screen's lists take longer than one frame (16 ms) or the launch work takes longer than 100 ms. On a real iPhone, the app logs how long it takes to sort the catalog and read each schedule (Console app, category "Performance").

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
**Business model:** free, no ads, with two optional support links in Settings: one to the Internet Archive's donation page and one to support EchoStation (Buy Me a Coffee). Have the lawyer confirm that support links are compatible with the Internet Archive's noncommercial-use terms.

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
- **Attribution:** every stream in the Library tab links to its archive item page (`sourcePage`) and can be reported as a copyright issue; Now Playing says "From the Internet Archive". Add a takedown contact and a fast path to drop an item from the catalog (reject in review UI, then publish).

**Accounts:** none. Favorites and settings stay on device; iCloud sync later.

**Analytics:** none. The app is free and collects no usage data. Crash reports come from Xcode Organizer. The bundled `PrivacyInfo.xcprivacy` declares no collected data.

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
- Hand-write `catalog.json` with ~20–40 real broadcasts: KYA, WABC and a few jingles/commercials.
- `/shared` JSON schemas for the catalog and schedules.
- A minimal TypeScript schedule generator (§9.1) with its core tests. This later becomes the pipeline's scheduler, so live mode is real from the start.
- Golden lookup fixtures (§10).

### M2 · Live dial on iPhone (~25–35 h)
- ✓ **M2.1 DONE:** Catalog loading (bundled JSON behind `CatalogRepository`), schedule lookup, live playback with seek-to-offset.
- ✓ **M2.2 DONE:** `NowPlayingResolver`, schedule-driven seek, `BundledScheduleRepository` with `Bundle.module` resources.
- ✓ **M2.3 DONE:** Radio tab: year strip, tuning scale, needle, tune knob, seek buttons (with three-phase static crossfade), ON/OFF power button, now-playing info, session persistence, prev/next disabled when one station.
- ✓ **M2 UI (ongoing):** LCD display panel (physical sage-green bezel, fixed palette, stable height across power states); fixed continuous frequency scale dial (FM 88–108 MHz / AM 520–1700 kHz) with red bar at real station frequency, tap-to-tune; band filter button cycles FM ↔ AM only.
- ✓ **Main controls bar (Figma 2003:7):** VOLUME knob (interactive drag, 0–1 range, persists); PLAY button (on/off visual state, always tappable); prev/next; RANDOM (cross-year, auto-switches year and band); SCAN (dedicated toggle button, uses the PLAY button's lit colors when active).
- ✓ **Scan mode:** AM → FM within each year, year-by-year; 10 s dwell (user-configurable); cancellable via SCAN button.
- ✓ **Preset buttons (Figma 2003:8):** 6 slots; hold 2 s to save (blinks 3×); tap to recall; hold 2 s when radio off to erase; per-preset year accent color; radio-off tap = no-op.
- ✓ **Preset persistence:** saved to `UserDefaults` as `stationId:year`; restored on launch.
- ✓ **Typography (§4d):** DIN Alternate Bold for faceplate labels and section headers; SF Monospaced for LCD and dial numerals.
- ✓ **Dimensional rendering (§4d):** year number glows in decade accent color; red needle has bloom shadow; glass panels have specular highlight along top edge.
- ✓ **Lock screen / remote commands:** `MPNowPlayingInfoCenter` populated on every tune (title, artist, album, live stream flag); `MPRemoteCommandCenter` wired for play/pause/toggle/next/previous; seek/skip commands disabled.
- ✓ **Haptics:** rigid detent click per station change; preset buttons give a light blip on touch-down, a selection tick on recall and a success notification on save/erase.
- ✓ **Year strip polish:** underline for years where the tuned station has content; year jumps keep the current station when it has content that year.
- ✓ **Air-date display:** precision-aware human-readable date replaces the stream title everywhere (§4b).
- ✓ **Static follows the volume dial.**
- ✓ **Break skipping in live mode** (§4.1, §9.2).
- ✓ **Portrait-only, app icon (light/dark) and privacy manifest.**
- ✓ **Tests — lookup conformance:** 15 `NowPlayingResolver` tests covering golden fixture probes, empty schedules, week rotation, `upNext` slicing, broadcast lookup, and break skipping (mid-break, mid-static, end-of-week wrap, raw `includeBreaks`). 5 `Catalog` tests cover air-date formatting by precision. Pipeline: 25 Vitest tests. All passing. (The iOS-only `UI` package can't run under macOS `swift test`; UI is verified through the simulator build.)
- ☐ **Tests — playback integration** *(future):* integration tests with a local HTTP test server: seek, failure skip, interruption handling. Requires test server scaffolding.
- ☐ **Tests — dial snapshot** *(future):* XCTest snapshot tests for `DialView` / `YearStripView`. Lower priority until design is fully locked.

### M3 · CarPlay → TestFlight #1 (~10–15 h)
- ✓ **Status (Dec 2026):** CarPlay Radio / Presets / Years tabs and the Now Playing template are implemented (§4c); a Years-tab refresh bug was fixed. Privacy manifest, app icon and portrait pinning are done. Remaining: verify on a real car/head unit with the entitlement and provisioning profile, then ship TestFlight #1. The "minimal Favorites" item below was replaced by Presets.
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
- Library tab, full Now Playing, Settings (presets, sleep timer, scan time, support links, about), 3-step intro, accessibility pass. (App icon is already done.)
- **TestFlight #2:** full v1 feature set, personal catalog.

### M7 · Public release track (time depends on legal review)
- Legal review (§10b) → decide the public catalog profile.
- App Review notes and documentation, privacy label, App Store listing and screenshots.
- Submit.

### Later
See `future-work.md`.

**Total to TestFlight #1:** about 55–75 h (M0–M3). **To full v1 on TestFlight:** about 125–175 h (M0–M6).

## 11. Risks
- **Music rights:** airchecks contain copyrighted songs, and since 2018 even pre-1972 recordings carry federal digital performance rights. Mitigated by the legal review gate and the `public` catalog profile (§10b).
- **App Review (5.2.3):** possible rejection or long back-and-forth over third-party streaming rights.
- **Archive availability:** source files can move or disappear; the catalog pipeline should check links.
- **Sparse coverage:** few airchecks exist for any given station, day and time, so the loop fallback will carry much of live mode.

## 12. Open questions
- Art direction: pick the specific wide technical sans; tune the amber values.
- Legal review outcomes (§10b).
- Spike results (§10c M0):
  - **Spike 1 (seek-archive-streams) — DONE.** All four archive.org files returned HTTP 206 (range requests supported). Time-to-audio from a cold seek: KYA 1967 Part 1 → 2.1 s, 2.6 s; WABC 1978 (20 MB) → 1.5 s; WABC Dan Ingram (67 MB, seek at 14 min) → 4.0 s. Seek with `toleranceBefore: .zero, toleranceAfter: 2s` is fast enough. **Conclusion:** clock-mirrored live-mode seek-to-offset is viable. Prefetch should begin ~2–3 s before the needle settles on a station to cover the worst case. No special proxy or server-side caching is needed.
  - **Spike 2 (tuning-audio-feel) — DONE.** Crossfade is smooth at all tested prefetch counts (2, 3, 4); no thermal issues at 4 streams. Linear volume curve sounds better than sqrt for this use case. **Conclusion:** prefetch up to 4 nearby streams; use linear volume ramp on distance-to-station for the crossfade.
  - **Spike 3 (alarmkit-stream) — DONE.** AlarmKit authorization (`.requestAuthorization()`) succeeds and returns `.authorized`. However, `AlarmManager.shared.schedule()` fails with `Error Domain=com.apple.AlarmKit.Alarm Code=0 "(null)"` — an internal framework error that fires before the documented `AlarmManager.AlarmError.maximumLimitReached` case would. Attempting to add an entitlement (`com.apple.developer.alarm`) was rejected by Xcode provisioning as "not a valid entitlement." **Conclusion:** AlarmKit requires an Apple-approved capability that is not available through the standard developer portal (similar to how CarPlay Audio required gated approval). The alarm clock feature in §9 must be redesigned for the near term: use `UNUserNotificationCenter` to fire a notification at the scheduled time; on tap, the app opens and immediately seeks to the right offset and plays. Apply for AlarmKit access as a follow-up once Apple makes the entitlement requestable. The `alarmUpdates` async sequence for auto-triggering audio on `.alerting` state remains the right long-term design.
  - **Spike 4 (whisper-time-checks) — DONE.** Ran whisper-cli 1.9.6 (base.en model) on the first 5 MB (~5 min) of 10 archive.org airchecks spanning KYA, WABC, CKLW, WCBS-FM, and KMPX (1965–1978). Results: 2 of 10 files had detected time checks (20%). Primary reason for misses: most KYA files begin with 5+ minutes of unbroken music — no DJ speech, nothing for Whisper to find. When DJ speech is present (WABC 1977), transcription accuracy is high: "W.A.B.C. Music time 12 minutes past five o'clock" transcribed verbatim. The regex patterns also missed several additional hits on WABC because DJs say times as words ("five oh five", "eight minutes past five") rather than digits — a systematic gap. **Conclusions:** (1) base.en model is accurate enough on 1970s broadcast-quality tape; small.en would help but isn't required. (2) The critical variable is where in the file DJ time checks occur — sampling only the first 5 min misses files that open with music. (3) The pipeline should sample multiple windows (e.g. 5–10 min intervals) rather than just the top. (4) Patterns must cover word-form times ("five oh five", "X minutes past/to Y"). (5) Manual reviewer confirmation remains necessary — Whisper is a first-pass triage tool, not a sole source of truth. Detection rate with multi-window sampling and improved patterns is estimated at 60–80%.
- **Known gaps and decisions pending (Dec 2026):**
  - **End of a program** advances to the next *station* in the current year (not the next entry on the same station). This is intended: when a stream ends the listener keeps moving through the year's dial. It only matters for break stitching (see `future-work.md`).
  - **Loading timeout / retry** TODO in §4b is still open.
  - **Catalog depth:** one broadcast for most station-years; more airchecks per station would make live mode feel less loop-like.
  - **CarPlay:** decide whether to keep static in the car and whether to add the Favorites tab (see `future-work.md`).
- Milestones / build plan.
