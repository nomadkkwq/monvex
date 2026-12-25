import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";

import { SubmitPayment } from "@/app/pay/payment-view";
import { AppProviders, useApp } from "@/components/providers";
import { fromBaseUnits, sumBaseUnits } from "@/lib/format";

vi.mock("next/navigation", () => ({ useSearchParams: () => new URLSearchParams() }));

afterEach(() => {
  cleanup();
  sessionStorage.clear();
});

const user = { id: "u", email: "a@b.c", display_name: null, role: "user", locale: "en", fiat_currency: "USD", created_at: "" };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status });

function Probe() {
  const { auth, restore } = useApp();
  return (
    <button type="button" onClick={restore}>
      {auth}
    </button>
  );
}

describe("restoring a session", () => {
  it("survives an unreachable API and signs in on the next attempt", async () => {
    sessionStorage.setItem("monvex.rt", "refresh-0");
    let online = false;
    vi.stubGlobal(
      "fetch",
      vi.fn(async (url: string) => {
        if (!online) throw new TypeError("Failed to fetch");
        if (url.endsWith("/auth/refresh")) return reply(200, { access_token: "a", refresh_token: "refresh-1", user });
        return reply(200, user);
      }),
    );
    render(
      <AppProviders>
        <Probe />
      </AppProviders>,
    );
    expect(await screen.findByText("unavailable")).toBeTruthy();
    expect(sessionStorage.getItem("monvex.rt")).toBe("refresh-0");

    online = true;
    fireEvent.click(screen.getByText("unavailable"));
    expect(await screen.findByText("signed-in")).toBeTruthy();
    vi.unstubAllGlobals();
  });

  it("is signed out without a stored session", async () => {
    render(
      <AppProviders>
        <Probe />
      </AppProviders>,
    );
    expect(await screen.findByText("signed-out")).toBeTruthy();
  });
});

describe("paying from another wallet", () => {
  it("sends the hash and explains a transaction that does not match", async () => {
    const onSubmit = vi.fn(async (hash: string) => hash === "0xgood-hash-1");
    render(<SubmitPayment verifying={false} onSubmit={onSubmit} />);
    const input = screen.getByLabelText(/Already paid/);
    const button = screen.getByRole("button", { name: "Check payment" }) as HTMLButtonElement;
    expect(button.disabled).toBe(true);

    fireEvent.change(input, { target: { value: "  0xwrong-hash " } });
    await act(async () => fireEvent.click(button));
    expect(onSubmit).toHaveBeenCalledWith("0xwrong-hash");
    expect(screen.getByText(/does not pay this request/)).toBeTruthy();

    fireEvent.change(input, { target: { value: "0xgood-hash-1" } });
    await act(async () => fireEvent.click(button));
    expect(screen.queryByText(/does not pay this request/)).toBeNull();
    expect((input as HTMLInputElement).value).toBe("");
  });
});

describe("exact amounts", () => {
  it("adds coins without floating point", () => {
    expect(sumBaseUnits(["100000000000000001", "200000000000000002"], 18)).toBe("0.300000000000000003");
    expect(sumBaseUnits(["1"], 18)).toBe(fromBaseUnits("1", 18));
    expect(sumBaseUnits([], 8)).toBe("0");
  });
});
