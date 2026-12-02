import { describe, expect, it } from "vitest";
import catalogSchema from "../../shared/schemas/catalog.schema.json" with { type: "json" };

describe("repo scaffold", () => {
  it("loads the shared catalog schema", () => {
    expect(catalogSchema.title).toBe("EchoStation catalog");
  });
});
