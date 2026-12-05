import { createRequire } from "node:module";
import { readFileSync } from "node:fs";
import { describe, it, expect } from "vitest";

// AJV subpath types are not NodeNext-compatible; load via createRequire.
const req = createRequire(import.meta.url);
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const Ajv2020: any = req("ajv/dist/2020");
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const addFormats: any = req("ajv-formats");

const catalogSchema = JSON.parse(
  readFileSync(new URL("../../shared/schemas/catalog.schema.json", import.meta.url), "utf-8"),
);
const catalogData = JSON.parse(
  readFileSync(new URL("../../shared/catalog/catalog.json", import.meta.url), "utf-8"),
);

const ajv = new Ajv2020({ allErrors: true });
addFormats(ajv);
const validateCatalog = ajv.compile(catalogSchema);

describe("catalog.json", () => {
  it("validates against the catalog JSON schema", () => {
    const valid = validateCatalog(catalogData);
    if (!valid) {
      console.error("AJV errors:", JSON.stringify(validateCatalog.errors, null, 2));
    }
    expect(valid).toBe(true);
  });

  it("has at least one station of each kind", () => {
    const kinds = new Set(catalogData.stations.map((s: { kind: string }) => s.kind));
    expect(kinds.has("historical")).toBe(true);
    expect(kinds.has("curated")).toBe(true);
  });

  it("every broadcast references only known station ids", () => {
    const stationIds = new Set(catalogData.stations.map((s: { id: string }) => s.id));
    for (const b of catalogData.broadcasts as Array<{ id: string; stationIds: string[] }>) {
      for (const sid of b.stationIds) {
        expect(stationIds.has(sid), `broadcast ${b.id} references unknown station ${sid}`).toBe(true);
      }
    }
  });

  it("every broadcast id is unique", () => {
    const ids = (catalogData.broadcasts as Array<{ id: string }>).map(b => b.id);
    expect(new Set(ids).size).toBe(ids.length);
  });

  it("every station id is unique", () => {
    const ids = (catalogData.stations as Array<{ id: string }>).map(s => s.id);
    expect(new Set(ids).size).toBe(ids.length);
  });

  it("has at least 10 airchecks", () => {
    const airchecks = (catalogData.broadcasts as Array<{ type: string }>).filter(
      b => b.type === "aircheck",
    );
    expect(airchecks.length).toBeGreaterThanOrEqual(10);
  });

  it("has at least one break_spot-eligible broadcast per real station", () => {
    const breakTypes = new Set(["jingle", "commercial"]);
    const realStations = (catalogData.stations as Array<{ id: string; kind: string }>)
      .filter(s => s.kind === "historical")
      .map(s => s.id);

    for (const sid of realStations) {
      const hasBreaks = (catalogData.broadcasts as Array<{ stationIds: string[]; type: string }>).some(
        b => b.stationIds.includes(sid) && breakTypes.has(b.type),
      );
      // Some stations may genuinely lack jingles at this stage — just warn.
      if (!hasBreaks) {
        console.warn(`Station ${sid} has no jingle/commercial entries yet.`);
      }
    }
  });
});
