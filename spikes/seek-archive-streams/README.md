# Spike 1: Seeking into archive.org streams

**Question:** Can `AVPlayer` start mid-file quickly on real archive.org MP3s?
Measure time-to-audio at a random offset; check whether the server honours range requests.

**Success criteria:** audio audible within ~3 s from a random offset.
**Failure:** >5 s or clipped/corrupt audio at the seek point.

## Running the spike

1. Open `SeekArchiveStreams.xcodeproj`.
2. Set the target device to any iPhone simulator or physical device.
3. Run. The app lists 3–5 real KYA/WABC archive URLs and a random-offset button.
4. Tap **Seek to random offset** on each URL and note the time-to-audio in the results list.

## What to measure

- Time from `-play()` to first audio (use `AVPlayerItem.isPlaybackLikelyToKeepUp` or
  the `timeControlStatus` observer).
- Whether the HTTP response includes `Accept-Ranges: bytes` (inspect with `URLSession`
  before handing to `AVPlayer`; logged to Xcode console).
- Any seek errors or playback stalls.

## Recording results

Record answers in `spec.md` §12 (Open questions → Spike 1 results):
- Typical / worst-case time-to-audio.
- Whether range requests work (and therefore whether offset-seek is reliable).
- Any stations or file formats that behave differently.
