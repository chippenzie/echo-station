#!/usr/bin/env node
// Spike 4: run whisper.cpp on archive.org airchecks and extract DJ time checks.
// Run with: node --experimental-strip-types run.ts

import { spawnSync } from "node:child_process";
import { mkdirSync, existsSync } from "node:fs";
import { join, basename } from "node:path";

const WHISPER_CMD = "whisper-cli";
// Point at the downloaded model. whisper-cli needs the .bin path, not a name.
const MODEL_PATH = process.env.WHISPER_MODEL ?? "/tmp/ggml-base.en.bin";
const CLIP_BYTES = 5 * 1024 * 1024; // first 5 MB ≈ 5 min of 128 kbps MP3
const TMP = "./tmp";

// Ten airchecks spanning stations and years. All confirmed reachable on archive.org.
// Spike 1 confirmed range requests on the KYA/WABC entries.
const TEST_URLS: Array<{ label: string; url: string }> = [
  { label: "KYA SF 1967-09-22",  url: "https://archive.org/download/KYA_San_Francisco_09-22-67/KYA%20San%20Francisco%2009-22-67%20%281%29.mp3" },
  { label: "KYA SF 1967-12-09",  url: "https://archive.org/download/KYA_San_Francisco_12-09-67/KYA%20San%20Francisco%2012-09-67%20%281%29.mp3" },
  { label: "KYA SF 1970-01-26",  url: "https://archive.org/download/KYA_San_Francisco_01-26-70/KYA%20San%20Francisco%2001-26-70%20%281%29.mp3" },
  { label: "KYA SF 1970-06-03",  url: "https://archive.org/download/KYA_San_Francisco_06-03-70/KYA%20San%20Francisco%2006-03-70%20%281%29.mp3" },
  { label: "WABC CFTP 1978-12",  url: "https://archive.org/download/cftp-wabc-1978-12/cftp-wabc-1978-12.mp3" },
  { label: "WABC Dan Ingram 1965-66", url: "https://archive.org/download/dan-ingram-compilation-wabc-1965-1966-scoped/Dan%20Ingram%20Compilation%20WABC%201966%2C%201987%20Scoped.mp3" },
  { label: "WABC Steve O'Brien 1977", url: "https://archive.org/download/wabc-steve-o-brien-1977-scoped/WABC%20Steve%20O%27Brien%201977%20Scoped.mp3" },
  { label: "CKLW 1970-03-17",    url: "https://archive.org/download/cklw-3-17-70-duke-roberts-pt.-1/CKLW%20%203-17-70%20%20Duke%20Roberts%20%20Pt.%201.mp3" },
  { label: "WCBS-FM 1970-10-06", url: "https://archive.org/download/wcbs-fm-10-6-1970-1/WCBS-FM%2010-6-1970-1.mp3" },
  { label: "KMPX SF 1967-12-09", url: "https://archive.org/download/KMPX_San_Francisco_12-09-67/KMPX%20San%20Francisco%2012-09-67%20%281%29.mp3" },
];

// Patterns that indicate a DJ time check in a transcript line.
const TIME_CHECK_RE = [
  /\bit'?s\s+(\d{1,2})[:\s](\d{2})\s*(a\.?m\.?|p\.?m\.?)?/i,
  /\b(\d{1,2})[:\s](\d{2})\s+(a\.?m\.?|p\.?m\.?)\b/i,
  /\b(quarter\s+(past|to)|half\s+past)\s+(\d{1,2})\b/i,
  /\b(\d{1,2})\s+minutes?\s+(before|after|past)\s+(\d{1,2})\b/i,
  /\b(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)\s+o['\s]?clock\b/i,
];

function downloadClip(url: string, dest: string): boolean {
  if (existsSync(dest)) return true;
  const result = spawnSync("curl", [
    "-s", "-L",
    "-H", `Range: bytes=0-${CLIP_BYTES - 1}`,
    "-o", dest,
    url,
  ]);
  return result.status === 0;
}

function runWhisper(audioPath: string): string {
  const result = spawnSync(WHISPER_CMD, [
    "--model", MODEL_PATH,
    "--output-txt",
    "--print-special", "false",
    audioPath,
  ], { encoding: "utf-8", maxBuffer: 10 * 1024 * 1024, timeout: 300_000 });

  if (result.error) return `whisper-cli error: ${result.error.message}`;
  return result.stdout + result.stderr;
}

function extractTimeChecks(transcript: string): Array<{ text: string; offsetSec: number }> {
  const hits: Array<{ text: string; offsetSec: number }> = [];
  // Whisper segment format: [hh:mm:ss.mmm --> hh:mm:ss.mmm]  text
  const tsRe = /\[(\d+):(\d+):(\d+\.\d+)\s*-->/;
  for (const line of transcript.split("\n")) {
    const tsMatch = line.match(tsRe);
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
  if (!existsSync(MODEL_PATH)) {
    console.error(`Model not found at ${MODEL_PATH}`);
    console.error("Download with: curl -L -o /tmp/ggml-base.en.bin 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin'");
    process.exit(1);
  }

  mkdirSync(TMP, { recursive: true });

  let totalFiles = 0, filesWithHits = 0, totalHits = 0;

  for (const { label, url } of TEST_URLS) {
    const name = basename(url, ".mp3").replace(/%20/g, "_").replace(/%27/g, "").slice(0, 60);
    const dest = join(TMP, `${name}.mp3`);

    console.log(`\n=== ${label} ===`);
    process.stdout.write(`  Downloading ${CLIP_BYTES / 1024 / 1024} MB clip… `);
    if (!downloadClip(url, dest)) {
      console.log("FAILED");
      continue;
    }
    console.log("ok");

    process.stdout.write("  Running Whisper… ");
    const transcript = runWhisper(dest);
    if (transcript.startsWith("whisper-cli error")) {
      console.log(transcript);
      continue;
    }
    console.log("done");

    totalFiles++;
    const hits = extractTimeChecks(transcript);
    if (hits.length === 0) {
      console.log("  No time checks detected in first 5 min.");
    } else {
      filesWithHits++;
      totalHits += hits.length;
      for (const h of hits) {
        const mins = Math.floor(h.offsetSec / 60);
        const secs = Math.floor(h.offsetSec % 60);
        console.log(`  ${mins}m${secs}s: ${h.text.substring(0, 100)}`);
      }
    }
  }

  console.log("\n=== Summary ===");
  console.log(`Files processed: ${totalFiles}/${TEST_URLS.length}`);
  console.log(`Files with time checks: ${filesWithHits}/${totalFiles} (${totalFiles ? Math.round(filesWithHits / totalFiles * 100) : 0}%)`);
  console.log(`Total time check hits: ${totalHits}`);
  console.log("\nRecord detection rate and accuracy in spec.md §12.");
}

main();
