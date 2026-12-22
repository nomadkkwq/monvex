import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";

import { ConfirmButton } from "@/components/confirm-button";
import { PriceChart } from "@/components/price-chart";
import { combineSeries, nearestIndex, parseSeries, project } from "@/lib/chart";

afterEach(cleanup);

const series = (points: [number, number][], synthetic = false) => ({
  points: points.map(([time, value]) => ({ time, value })),
  synthetic,
});

describe("series", () => {
  it("sorts points and drops broken ones", () => {
    const s = parseSeries({ synthetic: true, points: [[3, "1.5"], [1, "1.0"], [2, "n/a"]] });
    expect(s).toEqual({ synthetic: true, points: [{ time: 1, value: 1 }, { time: 3, value: 1.5 }] });
  });

  it("values holdings with the price known at each moment", () => {
    const s = combineSeries([
      { amount: 2, series: series([[0, 10], [10, 20], [20, 30]]) },
      { amount: 1, series: series([[5, 100], [15, 200], [25, 300]], true) },
    ]);
    expect(s.points.map((p) => [p.time, p.value])).toEqual([[5, 120], [15, 240], [25, 360]]);
    expect(s.synthetic).toBe(true);
  });

  it("gives nothing rather than a partial total", () => {
    expect(combineSeries([{ amount: 1, series: series([[0, 1], [1, 2]]) }, { amount: 1, series: series([]) }]).points).toEqual([]);
  });

  it("keeps a flat line inside the box", () => {
    expect(project(series([[0, 5], [1, 5]]).points, 100, 40).map((p) => p.y)).toEqual([20, 20]);
    expect(nearestIndex(series([[0, 1], [10, 1], [100, 1]]).points, 0.09)).toBe(1);
  });
});

describe("PriceChart", () => {
  it("describes itself, reads values by keyboard and repeats the data as a table", () => {
    render(<PriceChart series={series([[0, 10], [86_400_000, 30], [172_800_000, 20]])} range="1M" currency="USD" />);
    const chart = screen.getByRole("img");
    expect(chart.getAttribute("aria-label")).toBe("From $10.00 to $20.00. Low $10.00, high $30.00.");
    fireEvent.keyDown(chart, { key: "ArrowLeft" });
    expect(screen.getAllByText("$30.00")).toHaveLength(2); // reading + table row
    expect(document.querySelectorAll("tbody tr")).toHaveLength(3);
  });
});

describe("ConfirmButton", () => {
  it("acts only after the second, explicit click", () => {
    // jsdom has no dialog methods
    HTMLDialogElement.prototype.showModal = function () { this.open = true; };
    HTMLDialogElement.prototype.close = function () { this.open = false; };
    const act = vi.fn();
    render(<ConfirmButton label="Revoke" title="Revoke key?" confirmLabel="Yes, revoke" onConfirm={act}>Text</ConfirmButton>);
    fireEvent.click(screen.getByText("Revoke"));
    fireEvent.click(screen.getByText("Keep it"));
    expect(act).not.toHaveBeenCalled();
    fireEvent.click(screen.getByText("Revoke"));
    fireEvent.click(screen.getByText("Yes, revoke"));
    expect(act).toHaveBeenCalledOnce();
  });
});
