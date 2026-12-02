# Spike 2: Tuning audio feel

**Question:** Does the static/fade-in crossfade feel smooth while swiping?
How many streams can be prefetched before bandwidth or battery costs too much?

**Success criteria:** swiping the dial feels instant; audio from nearby stations
prefetches within ~1 s; memory and battery cost are acceptable on a physical device.

## Running the spike

1. Open `TuningAudioFeel.xcodeproj`.
2. Run on a **physical iPhone** (simulator audio latency is misleading for feel tests).
3. Swipe the dial left and right slowly and then quickly.
4. Observe: does static cross into station audio smoothly? Are there gaps or pops?
5. Try increasing `maxPrefetchedStreams` from 2 → 3 → 4 and repeat.

## What to measure

- Subjective smoothness of the crossfade (note in spec).
- Maximum comfortable prefetch count (beyond which battery/bandwidth is a concern).
- Whether `AVPlayerItem` pre-buffering via `AVQueuePlayer` helps vs. individual players.
- Crossfade duration that feels best (default 0.4 s; try 0.2 and 0.6).

## Recording results

Record answers in `spec.md` §12 (Open questions → Spike 2 results):
- Recommended prefetch count and crossfade duration.
- Any AVFoundation constraints discovered.
