import { cleanup, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it } from "vitest";

import { ErrorState, StatusBadge, errorMessage } from "@/components/ui";
import { ApiError } from "@/lib/api/client";

afterEach(cleanup);

describe("StatusBadge", () => {
  it("labels simulated records as demo, never as confirmed", () => {
    render(<StatusBadge status="simulated_paid" />);
    const badge = screen.getByText("Paid (demo simulation)");
    expect(badge.className).toContain("badge-demo");
  });

  it("shows pending as a warning", () => {
    render(<StatusBadge status="pending" />);
    expect(screen.getByText("Pending").className).toContain("badge-warning");
  });
});

describe("errors", () => {
  it("explains NOT_CONFIGURED integrations honestly", () => {
    const err = new ApiError(503, { code: "NOT_CONFIGURED", message: "x", retryable: false });
    expect(errorMessage(err)).toMatch(/not available yet/);
  });

  it("shows the request id for support", () => {
    const err = new ApiError(500, { code: "INTERNAL", message: "Unexpected error", retryable: true, request_id: "req-42" });
    render(<ErrorState error={err} />);
    expect(screen.getByRole("alert").textContent).toContain("req-42");
  });
});
