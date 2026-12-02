# Spike 4: Whisper time-check accuracy

**Question:** How many DJ time checks does whisper.cpp catch on old archive.org tapes,
and how accurate are the derived air-start times?

**Success criteria:** >60% of DJ time checks detected; derived air-start within ±5 min.
**Failure:** <30% detection or consistently >15 min off — in that case the pipeline
relies more on reviewer manual entry.

## Running the spike

Install whisper.cpp and download a small model:

```bash
brew install whisper-cpp
# or build from source: https://github.com/ggerganov/whisper.cpp
whisper-cli --version  # confirm it's available
```

Then run the analysis script:

```bash
node --experimental-strip-types run.ts
```

The script downloads 10 test airchecks, runs Whisper on the first 5 minutes of each,
and prints any detected time-check phrases with their offsets.

## What the script does

1. Downloads the first few MB of each test audio URL (via range request).
2. Runs `whisper-cli --model base.en --word-timestamps` on the clip.
3. Searches the word-level transcript for time-check patterns:
   - "it's [h]:[mm]", "quarter past/to", "X minutes before/after"
   - Station ID phrases ("KYA", "WABC", etc.)
4. For each hit: logs the transcript offset and estimated air-start (offset_in_file − transcript_offset).

## Recording results

Record answers in `spec.md` §12 (Open questions → Spike 4 results):
- Detection rate (time checks found / expected).
- Accuracy of derived air-start times.
- Whether `base.en` is accurate enough or a larger model is needed.
- Recommendation: rely on transcript vs. reviewer for time-of-day resolution.
