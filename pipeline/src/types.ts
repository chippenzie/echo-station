// Catalog and schedule types. Keep in sync with shared/schemas/*.schema.json (spec §8).

export type StationKind = "historical" | "curated";

export interface Station {
  id: string;
  kind: StationKind;
  name: string;
  callSign?: string;
  city?: string;
  frequency?: string;
  eraStart: number;
  eraEnd: number;
  timeZone: string;
  format: string;
  description?: string;
  artworkURL?: string;
}

export type BroadcastType = "aircheck" | "news" | "special_event" | "commercial" | "jingle";
export type AirDatePrecision = "exact" | "month" | "year" | "unknown";
export type DayPart = "morning" | "midday" | "afternoon" | "evening" | "overnight";
export type TimeSource = "metadata" | "transcript" | "reviewer" | "unknown";
export type MusicContent = "none" | "telescoped" | "full";

export interface Broadcast {
  id: string;
  archiveItemId: string;
  partIndex?: number;
  stationIds: string[];
  type: BroadcastType;
  title: string;
  airDate?: string; // YYYY-MM-DD (partial precision per airDatePrecision)
  airDatePrecision: AirDatePrecision;
  airStartLocal?: string; // HH:MM
  dayPart?: DayPart;
  timeSource: TimeSource;
  durationSec: number;
  audioURL: string;
  sourcePage: string;
  djNames: string[];
  musicContent: MusicContent;
  featured: boolean;
  notes?: string;
}

export interface Catalog {
  version: number; // YYYYMMDD##, set by `pnpm update-catalog`
  stations: Station[];
  broadcasts: Broadcast[];
}

export type ScheduleEntryKind = "program" | "break_spot" | "static";

export interface ScheduleEntry {
  startSec: number; // seconds from Monday 00:00 local
  broadcastId: string | null; // null for static
  kind: ScheduleEntryKind;
  durationSec: number;
}

export interface Schedule {
  stationId: string;
  year: number;
  catalogVersion: number; // the catalog update this schedule last changed in
  rotationWeeks: number;
  weeks: ScheduleEntry[][];
}
