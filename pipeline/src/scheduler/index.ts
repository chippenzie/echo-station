import type { Broadcast, Catalog, DayPart, Schedule, ScheduleEntry } from "../types.js";

// ── PRNG ─────────────────────────────────────────────────────────────────────

function djb2(s: string): number {
  let h = 5381;
  for (let i = 0; i < s.length; i++) {
    h = (Math.imul(h, 33) ^ s.charCodeAt(i)) >>> 0;
  }
  return h;
}

function mulberry32(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// The catalog version is left out on purpose: a schedule should only change when its own
// recordings or break clips do, not on every catalog update.
function makeRng(stationId: string, year: number, weekIndex: number): () => number {
  const seed = djb2(`${stationId}:${year}:${weekIndex}`);
  return mulberry32(seed);
}

// ── Date/timezone helpers ─────────────────────────────────────────────────────

interface LocalComponents {
  year: number;
  month: number;
  day: number;
  hour: number;
  minute: number;
  second: number;
  dayOfWeek: number; // 0=Sun … 6=Sat
}

const WEEKDAY_INDEX: Record<string, number> = {
  Sunday: 0, Monday: 1, Tuesday: 2, Wednesday: 3,
  Thursday: 4, Friday: 5, Saturday: 6,
};

function getLocalComponents(dt: Date, timeZone: string): LocalComponents {
  const fmt = new Intl.DateTimeFormat("en-US", {
    timeZone,
    year: "numeric", month: "numeric", day: "numeric",
    hour: "numeric", minute: "numeric", second: "numeric",
    weekday: "long",
    hourCycle: "h23",
  });
  const p = Object.fromEntries(fmt.formatToParts(dt).map(x => [x.type, x.value]));
  return {
    year: parseInt(p["year"]!),
    month: parseInt(p["month"]!),
    day: parseInt(p["day"]!),
    hour: parseInt(p["hour"]!) % 24,
    minute: parseInt(p["minute"]!),
    second: parseInt(p["second"]!),
    dayOfWeek: WEEKDAY_INDEX[p["weekday"]!] ?? 0,
  };
}

// Standard ISO week number (1–53). Year/month/day in local time.
function isoWeekNumber(year: number, month: number, day: number): number {
  const d = new Date(Date.UTC(year, month - 1, day));
  // Shift to nearest Thursday
  d.setUTCDate(d.getUTCDate() + 4 - ((d.getUTCDay() || 7)));
  const jan1 = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
  return Math.ceil(((d.getTime() - jan1.getTime()) / 86_400_000 + 1) / 7);
}

// Seconds elapsed since the most recent Monday 00:00 in the given timezone.
export function secondsSinceMonday(dt: Date, timeZone: string): number {
  const { dayOfWeek, hour, minute, second } = getLocalComponents(dt, timeZone);
  const isoDay = dayOfWeek === 0 ? 6 : dayOfWeek - 1; // 0=Mon … 6=Sun
  return isoDay * 86_400 + hour * 3_600 + minute * 60 + second;
}

// 0-indexed rotation slot: (isoWeek - 1) % rotationWeeks.
export function weekIndex(dt: Date, timeZone: string, rotationWeeks: number): number {
  const { year, month, day } = getLocalComponents(dt, timeZone);
  return (isoWeekNumber(year, month, day) - 1) % rotationWeeks;
}

// ── Day-part logic ────────────────────────────────────────────────────────────

function toDayPart(hour: number): DayPart {
  if (hour >= 6 && hour < 12) return "morning";
  if (hour >= 12 && hour < 14) return "midday";
  if (hour >= 14 && hour < 18) return "afternoon";
  if (hour >= 18 && hour < 23) return "evening";
  return "overnight";
}

function broadcastDayPart(b: Broadcast): DayPart | null {
  if (b.dayPart) return b.dayPart;
  if (b.airStartLocal) {
    return toDayPart(parseInt(b.airStartLocal.substring(0, 2)));
  }
  return null;
}

// 0=Mon … 6=Sun from an ISO date string "YYYY-MM-DD"; null if unavailable.
function broadcastIsoDay(b: Broadcast): number | null {
  if (!b.airDate || b.airDate.length < 10) return null;
  const d = new Date(b.airDate + "T12:00:00Z");
  const dow = d.getUTCDay(); // 0=Sun
  return dow === 0 ? 6 : dow - 1;
}

// ── Program picker (tiered selection per §9.1) ────────────────────────────────

function pick<T>(arr: T[], rng: () => number): T {
  return arr[Math.floor(rng() * arr.length)]!;
}

function pickProgram(
  programs: Broadcast[],
  cursorSec: number,
  lastUsed: Map<string, number>,
  reuseSkipSec: number,
  rng: () => number,
): Broadcast {
  const isoDay = Math.floor(cursorSec / 86_400) % 7; // 0=Mon
  const hour = Math.floor((cursorSec % 86_400) / 3_600);
  const curDayPart = toDayPart(hour);
  const isWeekend = isoDay >= 5;

  const eligible = (b: Broadcast) => {
    const last = lastUsed.get(b.id);
    return last === undefined || cursorSec - last >= reuseSkipSec;
  };

  const broadcastIsWeekend = (b: Broadcast) => {
    const d = broadcastIsoDay(b);
    return d !== null && d >= 5;
  };

  const withinHalfHour = (b: Broadcast) => {
    if (!b.airStartLocal) return false;
    const h = parseInt(b.airStartLocal.substring(0, 2));
    const m = parseInt(b.airStartLocal.substring(3, 5));
    const broadcastSec = h * 3_600 + m * 60;
    return Math.abs(broadcastSec - (cursorSec % 86_400)) <= 1_800;
  };

  // Tiers 1–4 respect the reuse window; tier 5 ignores it.
  const tiers: Array<(b: Broadcast) => boolean> = [
    b => eligible(b) && broadcastIsoDay(b) === isoDay && withinHalfHour(b),
    b => eligible(b) && broadcastIsWeekend(b) === isWeekend && broadcastDayPart(b) === curDayPart,
    b => eligible(b) && broadcastDayPart(b) === curDayPart,
    b => eligible(b),
    () => true,
  ];

  for (const pred of tiers) {
    const candidates = programs.filter(pred);
    if (candidates.length > 0) return pick(candidates, rng);
  }

  // Unreachable if programs.length > 0.
  return programs[0]!;
}

// ── Public API ────────────────────────────────────────────────────────────────

export interface GenerateOptions {
  catalog: Catalog;
  stationId: string;
  year: number;
  rotationWeeks?: number;
  reuseSkipHours?: number;
}

/** Generate rotation-week schedules for one station+year. Returns null if
 *  there is no matching material in the catalog. */
export function generateSchedule(opts: GenerateOptions): Schedule | null {
  const { catalog, stationId, year, rotationWeeks = 4, reuseSkipHours = 6 } = opts;

  const WEEK_SEC = 604_800; // 7 * 24 * 3600
  const REUSE_SKIP = reuseSkipHours * 3_600;

  const programs = catalog.broadcasts.filter(
    b =>
      b.stationIds.includes(stationId) &&
      b.airDate?.startsWith(String(year)) === true &&
      (b.type === "aircheck" || b.type === "news" || b.type === "special_event"),
  );
  if (programs.length === 0) return null;

  const breakSpots = catalog.broadcasts.filter(
    b =>
      b.stationIds.includes(stationId) &&
      (b.type === "jingle" || b.type === "commercial") &&
      b.airDate != null &&
      Math.abs(parseInt(b.airDate.substring(0, 4)) - year) <= 2,
  );

  const weeks: ScheduleEntry[][] = [];

  for (let wi = 0; wi < rotationWeeks; wi++) {
    const rng = makeRng(stationId, year, wi);
    const lastUsed = new Map<string, number>();
    const entries: ScheduleEntry[] = [];
    let cursor = 0;

    while (cursor < WEEK_SEC) {
      const remaining = WEEK_SEC - cursor;

      // Program
      const prog = pickProgram(programs, cursor, lastUsed, REUSE_SKIP, rng);
      const progDur = Math.min(prog.durationSec, remaining);
      entries.push({ startSec: cursor, broadcastId: prog.id, kind: "program", durationSec: progDur });
      lastUsed.set(prog.id, cursor);
      cursor += progDur;
      if (cursor >= WEEK_SEC) break;

      // Break spots (1–3)
      if (breakSpots.length > 0) {
        const numSpots = 1 + Math.floor(rng() * 3);
        for (let s = 0; s < numSpots && cursor < WEEK_SEC; s++) {
          const spot = pick(breakSpots, rng);
          const spotDur = Math.min(spot.durationSec, WEEK_SEC - cursor);
          entries.push({ startSec: cursor, broadcastId: spot.id, kind: "break_spot", durationSec: spotDur });
          cursor += spotDur;
        }
      }
      if (cursor >= WEEK_SEC) break;

      // Static interlude (1–2 s)
      const staticDur = Math.min(1 + Math.floor(rng() * 2), WEEK_SEC - cursor);
      entries.push({ startSec: cursor, broadcastId: null, kind: "static", durationSec: staticDur });
      cursor += staticDur;
    }

    weeks.push(entries);
  }

  return { stationId, year, catalogVersion: catalog.version, rotationWeeks, weeks };
}

// ── Lookup (§9.2) ─────────────────────────────────────────────────────────────

export interface NowPlayingResult {
  entry: ScheduleEntry;
  offsetSec: number;
  upNext: ScheduleEntry[];
}

/** Return the entry currently playing for the given listener date/time and
 *  station timezone, plus up to two upcoming entries. */
export function nowPlaying(
  schedule: Schedule,
  dt: Date,
  timeZone: string,
): NowPlayingResult | null {
  const wi = weekIndex(dt, timeZone, schedule.rotationWeeks);
  const week = schedule.weeks[wi];
  if (!week || week.length === 0) return null;

  const t = secondsSinceMonday(dt, timeZone);

  // Binary search: find rightmost entry with startSec ≤ t.
  let lo = 0;
  let hi = week.length - 1;
  while (lo < hi) {
    const mid = (lo + hi + 1) >> 1;
    if (week[mid]!.startSec <= t) lo = mid;
    else hi = mid - 1;
  }

  const entry = week[lo]!;
  return {
    entry,
    offsetSec: t - entry.startSec,
    upNext: week.slice(lo + 1, lo + 3),
  };
}
