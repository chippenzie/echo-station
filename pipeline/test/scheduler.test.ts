import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { describe, it, expect, beforeAll } from "vitest";
import { generateSchedule, nowPlaying, secondsSinceMonday, weekIndex } from "../src/scheduler/index.js";
import type { Catalog, Schedule } from "../src/types.js";

const catalog = JSON.parse(
  readFileSync(new URL("../../shared/catalog/catalog.json", import.meta.url), "utf-8"),
) as Catalog;

// ── generateSchedule ──────────────────────────────────────────────────────────

describe("generateSchedule", () => {
  it("returns null for a station+year with no material", () => {
    expect(generateSchedule({ catalog, stationId: "kya", year: 1964 })).toBeNull();
    expect(generateSchedule({ catalog, stationId: "wabc", year: 1980 })).toBeNull();
  });

  it("produces a schedule with the right shape", () => {
    const s = generateSchedule({ catalog, stationId: "kya", year: 1967 });
    expect(s).not.toBeNull();
    expect(s!.stationId).toBe("kya");
    expect(s!.year).toBe(1967);
    expect(s!.catalogVersion).toBe(catalog.version);
    expect(s!.rotationWeeks).toBe(4);
    expect(s!.weeks).toHaveLength(4);
  });

  it("covers exactly one week (604800 s) with no gaps or overlaps", () => {
    const s = generateSchedule({ catalog, stationId: "kya", year: 1967 })!;
    for (const [wi, week] of s.weeks.entries()) {
      let cursor = 0;
      for (const entry of week) {
        expect(entry.startSec, `week ${wi}: gap before entry`).toBe(cursor);
        expect(entry.durationSec, `week ${wi}: zero-length entry`).toBeGreaterThan(0);
        cursor += entry.durationSec;
      }
      expect(cursor, `week ${wi}: total != 604800`).toBe(604_800);
    }
  });

  it("is fully deterministic", () => {
    const s1 = generateSchedule({ catalog, stationId: "kya", year: 1967 });
    const s2 = generateSchedule({ catalog, stationId: "kya", year: 1967 });
    expect(JSON.stringify(s1)).toBe(JSON.stringify(s2));
  });

  it("produces different schedules for different weeks", () => {
    const s = generateSchedule({ catalog, stationId: "kya", year: 1967 })!;
    expect(JSON.stringify(s.weeks[0])).not.toBe(JSON.stringify(s.weeks[1]));
  });

  it("only references broadcastIds from the catalog", () => {
    const ids = new Set(catalog.broadcasts.map(b => b.id));
    const s = generateSchedule({ catalog, stationId: "kya", year: 1967 })!;
    for (const week of s.weeks) {
      for (const entry of week) {
        if (entry.broadcastId !== null) {
          expect(ids.has(entry.broadcastId), `unknown broadcastId ${entry.broadcastId}`).toBe(true);
        }
      }
    }
  });

  it("contains program, break_spot, and static entries", () => {
    const s = generateSchedule({ catalog, stationId: "kya", year: 1967 })!;
    const kinds = new Set(s.weeks.flatMap(w => w.map(e => e.kind)));
    expect(kinds.has("program")).toBe(true);
    expect(kinds.has("static")).toBe(true);
    // break_spots appear only when matching jingles exist
    const kyaJingles = catalog.broadcasts.filter(
      b => b.stationIds.includes("kya") &&
        (b.type === "jingle" || b.type === "commercial") &&
        b.airDate != null &&
        Math.abs(parseInt(b.airDate.substring(0, 4)) - 1967) <= 2,
    );
    if (kyaJingles.length > 0) {
      expect(kinds.has("break_spot")).toBe(true);
    }
  });

  it("plays every available program at least once per week", () => {
    // The tier-based selection and tier-5 fallback together ensure all programs get
    // airtime — no program is starved, even when the skip window is saturated.
    const s = generateSchedule({ catalog, stationId: "kya", year: 1967 })!;
    const availableIds = new Set(
      catalog.broadcasts
        .filter(
          b =>
            b.stationIds.includes("kya") &&
            b.airDate?.startsWith("1967") &&
            (b.type === "aircheck" || b.type === "news" || b.type === "special_event"),
        )
        .map(b => b.id),
    );
    for (const [wi, week] of s.weeks.entries()) {
      const played = new Set(week.filter(e => e.kind === "program").map(e => e.broadcastId));
      for (const id of availableIds) {
        expect(played.has(id), `week ${wi}: program ${id} never played`).toBe(true);
      }
    }
  });

  it("generates schedules for each station+year pair that has material", () => {
    const cases: Array<[string, number]> = [
      ["kya", 1967], ["kya", 1968], ["kya", 1970], ["kya", 1974],
      ["wabc", 1966], ["wabc", 1977], ["wabc", 1978],
      ["cklw", 1970],
      ["kmpx", 1967],
      ["wcbs-fm", 1970],
    ];
    for (const [stationId, year] of cases) {
      const s = generateSchedule({ catalog, stationId, year });
      expect(s, `${stationId} ${year} should have material`).not.toBeNull();
    }
  });
});

// ── nowPlaying ────────────────────────────────────────────────────────────────

describe("nowPlaying", () => {
  let kyaSchedule: Schedule;

  beforeAll(() => {
    kyaSchedule = generateSchedule({ catalog, stationId: "kya", year: 1967 })!;
  });

  it("returns an entry for a valid timestamp", () => {
    const dt = new Date("2026-11-23T14:30:00.000-08:00"); // Monday 14:30 PT
    const result = nowPlaying(kyaSchedule, dt, "America/Los_Angeles");
    expect(result).not.toBeNull();
    expect(result!.entry.kind).toBe("program");
    expect(result!.offsetSec).toBeGreaterThanOrEqual(0);
    expect(result!.offsetSec).toBeLessThan(result!.entry.durationSec);
  });

  it("offset + entry.startSec equals secondsSinceMonday", () => {
    const dt = new Date("2026-11-23T14:30:00.000-08:00");
    const result = nowPlaying(kyaSchedule, dt, "America/Los_Angeles");
    const t = secondsSinceMonday(dt, "America/Los_Angeles");
    expect(result!.entry.startSec + result!.offsetSec).toBe(t);
  });

  it("returns up to 2 upNext entries", () => {
    const dt = new Date("2026-11-23T14:30:00.000-08:00");
    const result = nowPlaying(kyaSchedule, dt, "America/Los_Angeles");
    expect(result!.upNext.length).toBeGreaterThanOrEqual(0);
    expect(result!.upNext.length).toBeLessThanOrEqual(2);
  });

  it("produces consistent results (deterministic)", () => {
    const dt = new Date("2026-11-23T10:00:00.000-08:00");
    const r1 = nowPlaying(kyaSchedule, dt, "America/Los_Angeles");
    const r2 = nowPlaying(kyaSchedule, dt, "America/Los_Angeles");
    expect(JSON.stringify(r1)).toBe(JSON.stringify(r2));
  });

  it("advances correctly one second later", () => {
    const dt = new Date("2026-11-23T14:30:00.000-08:00");
    const dtPlus1 = new Date("2026-11-23T14:30:01.000-08:00");
    const r = nowPlaying(kyaSchedule, dt, "America/Los_Angeles");
    const rPlus1 = nowPlaying(kyaSchedule, dtPlus1, "America/Los_Angeles");
    // Either the same entry with offset+1, or a new entry at offset 0
    if (r!.entry.broadcastId === rPlus1!.entry.broadcastId) {
      expect(rPlus1!.offsetSec).toBe(r!.offsetSec + 1);
    } else {
      expect(rPlus1!.offsetSec).toBe(0);
    }
  });

  it("wraps across the week boundary (Sunday 23:59:59 → Monday 00:00:00)", () => {
    // ISO week 48, 2026: Monday Nov 23 → Sunday Nov 29
    const sunday = new Date("2026-11-29T23:59:59.000-08:00");
    const monday = new Date("2026-11-30T00:00:00.000-08:00");
    const rSun = nowPlaying(kyaSchedule, sunday, "America/Los_Angeles");
    const rMon = nowPlaying(kyaSchedule, monday, "America/Los_Angeles");
    expect(rSun).not.toBeNull();
    expect(rMon).not.toBeNull();
    // Monday 00:00 is t=0, so startSec=0 for the first entry in the week
    expect(rMon!.entry.startSec).toBe(0);
    expect(rMon!.offsetSec).toBe(0);
  });

  it("selects the correct rotation week", () => {
    // ISO week 47 → (47-1) % 4 = 2; ISO week 48 → (48-1) % 4 = 3
    const week47 = new Date("2026-11-16T12:00:00.000-08:00"); // Mon Nov 16
    const week48 = new Date("2026-11-23T12:00:00.000-08:00"); // Mon Nov 23
    expect(weekIndex(week47, "America/Los_Angeles", 4)).toBe(2);
    expect(weekIndex(week48, "America/Los_Angeles", 4)).toBe(3);
    const r47 = nowPlaying(kyaSchedule, week47, "America/Los_Angeles");
    const r48 = nowPlaying(kyaSchedule, week48, "America/Los_Angeles");
    // Different rotation weeks should (almost always) have a different program at the same time
    // We just verify they both return a valid entry
    expect(r47).not.toBeNull();
    expect(r48).not.toBeNull();
  });
});

// ── Golden fixtures (shared/fixtures/lookup/) ─────────────────────────────────

describe("golden lookup fixtures", () => {
  const FIXTURE_PATH = new URL(
    "../../shared/fixtures/lookup/kya-1967.json",
    import.meta.url,
  );

  it("generates or verifies the kya-1967 golden fixture", () => {
    const schedule = generateSchedule({ catalog, stationId: "kya", year: 1967 })!;

    // Timestamps that exercise different days and times of day.
    const probes: Array<{ label: string; iso: string; tz: string }> = [
      { label: "Mon 00:00:00 PT", iso: "2026-11-23T00:00:00.000-08:00", tz: "America/Los_Angeles" },
      { label: "Mon 14:30:00 PT", iso: "2026-11-23T14:30:00.000-08:00", tz: "America/Los_Angeles" },
      { label: "Wed 09:00:00 PT", iso: "2026-11-25T09:00:00.000-08:00", tz: "America/Los_Angeles" },
      { label: "Sat 20:15:00 PT", iso: "2026-11-28T20:15:00.000-08:00", tz: "America/Los_Angeles" },
      { label: "Sun 23:59:59 PT", iso: "2026-11-29T23:59:59.000-08:00", tz: "America/Los_Angeles" },
    ];

    type Case = {
      label: string;
      iso: string;
      tz: string;
      expected: { broadcastId: string | null; startSec: number; offsetSec: number };
    };

    if (existsSync(FIXTURE_PATH)) {
      // Verify existing fixture
      const fixture = JSON.parse(readFileSync(FIXTURE_PATH, "utf-8")) as { cases: Case[] };
      for (const c of fixture.cases) {
        const result = nowPlaying(schedule, new Date(c.iso), c.tz);
        expect(result, `no result for ${c.label}`).not.toBeNull();
        expect(result!.entry.broadcastId, c.label).toBe(c.expected.broadcastId);
        expect(result!.entry.startSec, c.label).toBe(c.expected.startSec);
        expect(result!.offsetSec, c.label).toBe(c.expected.offsetSec);
      }
    } else {
      // Generate fixture on first run
      const cases: Case[] = probes.map(({ label, iso, tz }) => {
        const result = nowPlaying(schedule, new Date(iso), tz)!;
        return {
          label,
          iso,
          tz,
          expected: {
            broadcastId: result.entry.broadcastId,
            startSec: result.entry.startSec,
            offsetSec: result.offsetSec,
          },
        };
      });

      writeFileSync(
        FIXTURE_PATH,
        JSON.stringify({ schedule, cases }, null, 2) + "\n",
        "utf-8",
      );
      console.log(`\nGenerated golden fixture: ${FIXTURE_PATH.pathname}`);
      // Test passes on first run; subsequent runs verify against the file.
      expect(cases).toHaveLength(probes.length);
    }
  });
});
