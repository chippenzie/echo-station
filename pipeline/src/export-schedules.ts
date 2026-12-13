#!/usr/bin/env node
// Generates pre-computed schedule JSON for all station+year pairs in the catalog.
// Output: shared/schedules/{stationId}-{year}.json

import { writeFileSync, mkdirSync } from "node:fs";
import { resolve, dirname } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { createRequire } from "node:module";
import { generateSchedule } from "./scheduler/index.js";
import type { Catalog } from "./types.js";

const req = createRequire(import.meta.url);
const catalog: Catalog = req("../../shared/catalog/catalog.json");

const __dir = dirname(fileURLToPath(import.meta.url));
const outDir = resolve(__dir, "../../shared/schedules");
mkdirSync(outDir, { recursive: true });

const PROGRAM_TYPES = new Set(["aircheck", "news", "special_event"]);

const pairs = new Set<string>();
for (const b of catalog.broadcasts) {
  if (PROGRAM_TYPES.has(b.type) && b.airDate) {
    const year = parseInt(b.airDate.substring(0, 4));
    if (!isNaN(year)) {
      for (const sid of b.stationIds) {
        pairs.add(`${sid}:${year}`);
      }
    }
  }
}

let generated = 0;
for (const pair of [...pairs].sort()) {
  const [stationId, yearStr] = pair.split(":");
  const year = parseInt(yearStr!);
  const schedule = generateSchedule({ catalog, stationId: stationId!, year });
  if (schedule) {
    const path = resolve(outDir, `${stationId}-${year}.json`);
    writeFileSync(path, JSON.stringify(schedule) + "\n");
    console.log(`  ${stationId}-${year}.json (${schedule.weeks[0]!.length} entries/week)`);
    generated++;
  }
}

console.log(`\n${generated} schedule files written to shared/schedules/`);
