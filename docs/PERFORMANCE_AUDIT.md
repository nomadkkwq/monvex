# Performance audit

Measured on the development PC (Windows 11) on 2026-12-22. Flutter numbers come from debug builds in the test runner: use them only to compare before with after on this machine. There was no physical phone, so **frame times on a device are not measured**.

How to repeat: `flutter test benchmark/wallet_bench_test.dart` in `apps/mobile`; `tools/bench/bench_backend.py` for the API; `tools/lighthouse/run_lh.py` for the web.

## Findings

| ID | Finding | Effect |
|---|---|---|
| P1 | Deriving the wallet keys and signing ran on the UI thread | The screen freezes during a send |
| P2 | Marking notifications as read reloaded the whole network history | 4 extra network requests each time |
| P3 | The history list built every row up front | Slower opening with long histories |
| P4 | The home screen was one widget listening to everything | Any change redraws the whole screen |
| P5 | Status polling ran every 15 s even with nothing pending, or in the background | Wasted battery and traffic |
| P6 | Password hashing blocked the API event loop | All requests wait while someone signs in |
| P7 | The list of payment requests sorted every request of the user | Slower as merchants grow |
| P8 | The poller scanned the whole payment request table | Slower as the table grows |

## Results

### Backend (PostgreSQL 18, 2026-12-22)

| What | Before | After |
|---|---|---|
| P6: longest stall of the API during 36 sign-ins | 715 ms | 45 ms |
| P6: time to finish those 36 sign-ins | 2.56 s | **3.52 s, slower** |
| P7: list of payment requests | 2.127 ms | 0.056 ms |
| P8: poller query | 0.697 ms | 0.072 ms |

The sign-ins take longer in total on purpose: hashing now uses at most 4 threads, so the rest of the API keeps answering.

### Mobile (debug build in the test runner, 2026-12-22)

| What | Before | After |
|---|---|---|
| P1: deriving the wallet keys | 539 ms on the UI thread | 431 ms in the background. Same code: the gain is that the screen does not freeze, not the time |
| P2: network requests after "mark all read" | 4 | 0 |
| P3: first opening of the history | 1184 ms | 1107 ms, within the noise. The list is built lazily now, but this test does not show a gain |

P4 and P5 were changed but have no number. P4: the home screen is split into parts that redraw on their own. P5: polling runs only while something is pending and the app is on screen. Signing itself still runs on the UI thread.

### Web (Lighthouse 12, mobile preset, gzip, 2026-12-23)

Median of 5 runs, old and new build in turn. Other programs were running on the PC, so blocking time (TBT) varies a lot between runs: 107 to 1222 ms on the landing page.

| Page | Build | Score | FCP | LCP | TBT | CLS | Transfer |
|---|---|---|---|---|---|---|---|
| `/` | before | 94 | 0.61 s | 2.31 s | 233 ms | 0 | 199 KB |
| `/` | after | 93 | 0.61 s | 2.27 s | 284 ms | 0 | 201 KB |
| `/app/login/` | before | 97 | 0.68 s | 2.42 s | 100 ms | 0 | 214 KB |
| `/app/login/` | after | 97 | 0.68 s | 2.41 s | 104 ms | 0 | 215 KB |

The website did **not** get faster. The new design, animations, chart and stricter script policy cost 1 to 2 KB per page and no measurable time. No animation library was added. Accessibility stays at 100.

Measuring caught one mistake on the way: the signs ₮, Ξ and ₿ on the landing page made the browser load extra font files (303 KB, LCP 2.84 s). They are drawn as SVG now.
