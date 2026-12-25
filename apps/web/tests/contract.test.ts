import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import { PATHS } from "@/lib/api/endpoints";

// docs/api/openapi.json is exported from the FastAPI app (apps/backend/scripts/export_openapi.py).
const spec = JSON.parse(readFileSync(path.resolve(__dirname, "../../../docs/api/openapi.json"), "utf8")) as {
  paths: Record<string, Record<string, unknown>>;
};

describe("API contract", () => {
  it.each(Object.entries(PATHS))("%s (%s) exists in the backend OpenAPI document", (_name, p) => {
    expect(Object.keys(spec.paths)).toContain(`/v1${p}`);
  });

  it("the backend never exposes a route that accepts wallet secrets", () => {
    const text = JSON.stringify(spec).toLowerCase();
    for (const forbidden of ["mnemonic", "private_key", "privatekey", "seed_phrase"]) {
      expect(text.includes(`"${forbidden}"`)).toBe(false);
    }
  });
});
