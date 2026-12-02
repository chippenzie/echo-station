#!/usr/bin/env node
// Spike 4: run whisper.cpp on archive.org airchecks and extract DJ time checks.
// Run with: node --experimental-strip-types run.ts

import { execSync, spawnSync } from "node:child_process";
import { createWriteStream, mkdirSync, existsSync } from "node:fs";
import { join, basename } from "node:path";
import https from "node:https";

const WHISPER_CMD = "whisper-cli"; // adjust if installed elsewhere
const MODEL = "base.en";           // upgrade to small.en for better accuracy
const CLIP_BYTES = 5 * 1024 * 1024; // first 5 MB (~5 min of a typical 128 kbps MP3)
const TMP = "./tmp";

// Ten test airchecks — replace with real archive.org MP3 URLs.
const TEST_URLS: string[] = [
  "https://archive.org/download/KYA_San_Francisco_06-05-70/KYA_San_Francisco_06-05-70.mp3",
  "https://archive.org/download/WABC77_1962-78/WABC77_1962-78.mp3",
  // Add 8 more real URLs here before running the spike.
];

// Patterns that indicate a DJ time check in the transcript.
const TIME_CHECK_RE = [
  /\bit'?s\s+(\d{1,2})[:\s](\d{2})\s*(a\.?m\.?|p\.?m\.?)?/i,
  /\b(\d{1,2})[:\s](\d{2})\s+(a\.?m\.?|p\.?m\.?)\b/i,
  /\b(quarter\s+(past|to)|half\s+past)\s+(\d{1,2})\b/i,
  /\b(\d{1,2})\s+minutes?\s+(before|after|past)\s+(\d{1,2})\b/i,
];

function downloadClip(url: string, dest: string): boolean {
  if (existsSync(dest)) return true;
  try {
    // Use curl with Range header to fetch only the first CLIP_BYTES.
    const result = spawnSync("curl", [
      "-s", "-L",
      "-H", `Range: bytes=0-${CLIP_BYTES - 1}`,
      "-o", dest,
      url,
    ]);
    return result.status === 0;
  } catch {
    return false;
  }
}

function runWhisper(audioPath: string): string {
  try {
    const result = spawnSync(WHISPER_CMD, [
      "--model", MODEL,
      "--word-timestamps",
      "--output-txt",
      audioPath,
    ], { encoding: "utf-8", maxBuffer: 10 * 1024 * 1024 });
    return result.stdout + result.stderr;
  } catch (e) {
    return `whisper-cli failed: ${e}`;
  }
}

function extractTimeChecks(transcript: string): Array<{ text: string; offsetSec: number }> {
  const hits: Array<{ text: string; offsetSec: number }> = [];
  // Whisper word-level output: [hh:mm:ss.mmm --> hh:mm:ss.mmm]  word
  const lineRe = /\[(\d+):(\d+):(\d+\.\d+)\s*-->/;
  for (const line of transcript.split("\n")) {
    const tsMatch = line.match(lineRe);
    if (!tsMatch) continue;
    const offsetSec = Number(tsMatch[1]) * 3600 + Number(tsMatch[2]) * 60 + Number(tsMatch[3]);
    for (const re of TIME_CHECK_RE) {
      if (re.test(line)) {
        hits.push({ text: line.trim(), offsetSec });
        break;
      }
    }
  }
  return hits;
}

async function main() {
  mkdirSync(TMP, { recursive: true });

  for (const url of TEST_URLS) {
    const name = basename(url, ".mp3");
    const dest = join(TMP, `${name}.mp3`);

    console.log(`\n=== ${name} ===`);
    console.log(`Downloading clip (${CLIP_BYTES / 1024 / 1024} MB)…`);
    if (!downloadClip(url, dest)) {
      console.log("  FAILED to download");
      continue;
    }

    console.log("Running Whisper…");
    const transcript = runWhisper(dest);
    const hits = extractTimeChecks(transcript);

    if (hits.length === 0) {
      console.log("  No time checks detected.");
    } else {
      for (const h of hits) {
        console.log(`  offset ${h.offsetSec.toFixed(1)}s: ${h.text.substring(0, 80)}`);
      }
    }
  }

  console.log("\nDone. Record detection rate and accuracy in spec.md §12.");
}

main();
