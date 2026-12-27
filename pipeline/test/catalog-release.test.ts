import { readFileSync } from "node:fs";
import { describe, it, expect } from "vitest";
import {
  catalogContentHash, formatSchedule, isCatalogVersion, nextCatalogVersion, readCompressedScheduleFiles,
  readScheduleFiles, scheduleFiles, type CatalogLock,
} from "../src/catalog-release.js";
import {
  APP_CATALOG_PATH, APP_SCHEDULES_DIR, CATALOG_LOCK_PATH, CATALOG_PATH, SCHEDULES_DIR,
} from "../src/paths.js";
import { generateSchedule } from "../src/scheduler/index.js";
import type { Catalog } from "../src/types.js";

const catalogText = readFileSync(CATALOG_PATH, "utf-8");
const catalog = JSON.parse(catalogText) as Catalog;

describe("catalog version", () => {
  const dec27 = new Date(2026, 11, 27, 23, 59);

  it("starts each day at 01", () => {
    expect(nextCatalogVersion(1, dec27)).toBe(2026122701);
    expect(nextCatalogVersion(2026122605, dec27)).toBe(2026122701);
    expect(nextCatalogVersion(2026122701, new Date(2027, 0, 2))).toBe(2027010201);
  });

  it("counts up within a day", () => {
    expect(nextCatalogVersion(2026122701, dec27)).toBe(2026122702);
    expect(nextCatalogVersion(2026122709, dec27)).toBe(2026122710);
  });

  it("never goes down if the clock does", () => {
    expect(nextCatalogVersion(2026122801, dec27)).toBe(2026122802);
  });

  it("stops at 99 a day", () => {
    expect(() => nextCatalogVersion(2026122799, dec27)).toThrow();
  });

  it("only accepts a real date and a count from 01", () => {
    expect(isCatalogVersion(2028022901)).toBe(true);
    for (const bad of [1, 20261227, 2026122700, 2026130101, 2026022901, 2026023001]) {
      expect(isCatalogVersion(bad), String(bad)).toBe(false);
    }
  });

  it("ignores the version and formatting when looking for changes", () => {
    const hash = catalogContentHash(catalog);
    expect(catalogContentHash({ ...catalog, version: 5 })).toBe(hash);
    expect(catalogContentHash({ ...catalog, stations: catalog.stations.slice(1) })).not.toBe(hash);
  });
});

/** The names of files that were added, removed or changed. */
function changedFiles(a: Map<string, string>, b: Map<string, string>): string[] {
  return [...new Set([...a.keys(), ...b.keys()])].filter(name => a.get(name) !== b.get(name)).sort();
}

describe("formatSchedule", () => {
  it("puts each entry on its own line without changing the data", () => {
    const schedule = generateSchedule({ catalog, stationId: "kya", year: 1967 })!;
    const text = formatSchedule(schedule);
    expect(JSON.parse(text)).toEqual(schedule);
    expect(text.split("\n").filter(line => line.includes('"startSec"'))).toHaveLength(schedule.weeks.flat().length);
  });
});

describe("schedules after a catalog update", () => {
  const before = scheduleFiles(catalog, new Map());
  const update = (edit: (broadcasts: Catalog["broadcasts"]) => Catalog["broadcasts"]) =>
    scheduleFiles({ ...catalog, version: 2099010101, broadcasts: edit(catalog.broadcasts) }, before);

  it("stay the same when only text changed", () => {
    const after = update(all => all.map(b => ({ ...b, title: `${b.title} (fixed)` })));
    expect(changedFiles(before, after)).toEqual([]);
  });

  it("change only for the station and year that got a recording", () => {
    const kya = catalog.broadcasts.find(b => b.id === "kya-1967-09-22-p1")!;
    const after = update(all => [...all, { ...kya, id: "new", stationIds: ["kya"] }]);
    expect(changedFiles(before, after)).toEqual(["kya-1967.json"]);
    expect(JSON.parse(after.get("kya-1967.json")!).catalogVersion).toBe(2099010101);
  });
});

// If one of these fails, catalog.json was edited without running the command.
describe("released catalog (fix: run `pnpm update-catalog` in pipeline/)", () => {
  it("has a date-based version", () => {
    expect(isCatalogVersion(catalog.version)).toBe(true);
  });

  it("got a new version when its content changed", () => {
    const lock = JSON.parse(readFileSync(CATALOG_LOCK_PATH, "utf-8")) as CatalogLock;
    expect({ version: catalog.version, contentHash: catalogContentHash(catalog) }).toEqual(lock);
  });

  it("is the one bundled in the app", () => {
    expect(readFileSync(APP_CATALOG_PATH, "utf-8") === catalogText).toBe(true);
  });

  it("has up-to-date schedules in shared/schedules", () => {
    const current = readScheduleFiles(SCHEDULES_DIR);
    expect(changedFiles(scheduleFiles(catalog, current), current)).toEqual([]);
  });

  it("has the same schedules in the app, all compressed", () => {
    expect(changedFiles(readScheduleFiles(SCHEDULES_DIR), readCompressedScheduleFiles(APP_SCHEDULES_DIR))).toEqual([]);
    expect([...readScheduleFiles(APP_SCHEDULES_DIR).keys()]).toEqual([]);
  });
});
