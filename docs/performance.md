# Performance measurements

## Real launcher shortcut and result-list timing

On this M1 Pro (macOS 27.2.1), the installed Better Spotlight **0.1.0 (build 1)** exposed a Safari result **838 ms sooner at the median** than Apple's Spotlight UI for `saf` (44.25 vs 882.62 ms). This is an **Accessibility measurement**, not a screen-frame measurement or a general speedup across searches.

| Warm metric, ms (median / p95) | Better Spotlight | Apple Spotlight |
|---|---:|---:|
| Post ⌘ Space → on-screen window and focused empty field | 26.09 / 33.42 | 91.05 / 114.43 |
| Post `saf` → field contains `saf` and Safari exists in the result list | 19.05 / 26.40 | 790.69 / 813.69 |
| Post ⌘ Space → Safari in the result list | **44.25 / 55.85** | **882.62 / 909.15** |

Each run used one warmup and 20 recorded trials. The harness posted the entire query as one text event as soon as the field was ready, verified the result in the same window, cleared the query, and dismissed the launcher. The medians of the phases need not sum to the median total. See [raw trials](../benchmarks/results/m1-pro-launcher-ax.csv) and [the protocol](benchmark.md#launcher-ui-protocol).

Apple's actual search window belonged to **Siri AI 1.0 (3605.10.2.14.13), `com.apple.campo`**: the focused field identified itself as `SpotlightSearchField` and the applications result cell contained `Safari.app`. Better Spotlight returned `Safari`. The older standalone `Spotlight.app` did not need to launch. Apple also served other result categories; its inline completion can precede its result-list cell. The observer polls accessibility and window metadata, which incurs overhead. Screen Recording permission was unavailable; neither the first visible match nor physical keyboard/display latency was timed.

### Process resources in the UI trial

In three paired 30-second windows after the warm runs, neither host had a nontransparent on-screen window at the sample boundaries:

| Main process | CPU seconds in each window | Endpoint physical footprint (MiB) | Package-idle wakeups |
|---|---|---|---|
| Better Spotlight (installed build) | 0.000596, 0.003786, 0.000000 | 30.02, 30.02, 30.02 | 0, 0, 0 |
| Siri AI (shared Apple host) | 0.004731, 0.003496, 0.001821 | 311.44, 311.43, 311.43 | 0, 0, 0 |

Over the complete automated runs (one warmup plus 20 measured trials, including cleanup, waits and AX servicing), Better Spotlight used **1.31 CPU seconds in 23.32 wall seconds**, and the Apple host used **21.25 CPU seconds in 44.46 wall seconds**. These are process counters, not total system cost. The Apple host also serves Siri; helpers, indexing services and WindowServer are outside both measurements. These figures do **not** establish a RAM or CPU saving from disabling Spotlight or switching launchers.

## Warm app-name lookup: Spotlight index vs. Better Spotlight Catalog

On this Mac, each of five queries ran 20 times after warmup. Per-query medians were **0.0037–0.0068 ms** in the in-process catalog and **116.73–122.23 ms** through Apple's public `NSMetadataQuery` API, from query start to initial-gather completion. Both APIs returned identical app-bundle paths on every trial. See [the reproduction instructions](benchmark.md).

| Query | Matches | Rust Catalog median / p95 (ms) | Apple Spotlight index median / p95 (ms) |
|---|---:|---:|---:|
| `safari` | 1 | 0.0054 / 0.0060 | 121.1993 / 125.5751 |
| `terminal` | 1 | 0.0067 / 0.0073 | 119.3329 / 126.1869 |
| `settings` | 1 | 0.0068 / 0.0071 | 121.5894 / 126.9422 |
| `messages` | 1 | 0.0067 / 0.0070 | 116.7267 / 123.8579 |
| `photo` | 2 | 0.0037 / 0.0043 | 122.2264 / 127.6805 |

Both searches used only `/Applications` and `/System/Applications`, with app bundles matched by name substring. The Rust benchmark compiles the production `src/catalog.rs` directly and constructs its catalog from those two roots only. Apple's metadata predicate requires `com.apple.application-bundle` and applies the same case-insensitive substring to `kMDItemFSName`. The match sets were compared path-for-path across all **5 × 20** measured trials:

| Query | Verified result paths |
|---|---|
| `safari` | `/Applications/Safari.app` |
| `terminal` | `/System/Applications/Utilities/Terminal.app` |
| `settings` | `/System/Applications/System Settings.app` |
| `messages` | `/System/Applications/Messages.app` |
| `photo` | `/System/Applications/Photo Booth.app`; `/System/Applications/Photos.app` |

These numbers are **not equivalent latency boundaries**: Rust measures a cached in-memory search, while Spotlight includes asynchronous query startup and initial-result gathering over its existing index. Both perform the same requested name match and produce the same paths; this is a useful index/API baseline, not a claim that the complete launchers have equal work. Timings exclude app-panel opening and indexing itself.

## Better Spotlight idle resources

The universal **1.0.1 (build 1.0.1)** from [hosted CI run 46530934405](https://github.com/n1snt/better-spotlight/actions/runs/46530934405) had **29.11 MiB** endpoint physical footprint in all three consecutive windows. Median CPU was **0.0015% of one core** over 30 s. No package-idle wakeups were attributed to this process.

| Window | Elapsed seconds | CPU seconds | End footprint (bytes) | Package-idle wakeups |
|---|---:|---:|---:|---:|
| 1 | 30.0052 | 0.000711 | 30,524,352 | 0 |
| 2 | 30.0016 | 0.000453 | 30,524,352 | 0 |
| 3 | 30.0041 | 0.000000 | 30,524,352 | 0 |

This was one arm64 process, not three independent launches. We copied the CI-signed app to a temporary directory, used an isolated home, allowed at least ten seconds to settle, and verified that its PID was inactive with no on-screen windows before and after sampling. The executable SHA-256 was `709ac13db5878c2fa80fa52c548f46f6c7503fbfba9fd5ec96bca91306050bc2` at [826330f](https://github.com/n1snt/better-spotlight/commit/826330f56362b4ef391717853822d6518ce720f5). Later release preparation changed only CI, docs and benchmark tools. The universal `.app` contains **2,145,208** regular-file bytes versus **2,887,932** in the system's `Spotlight.app`; neither figure includes shared frameworks, indexes, services or download compression.

### Earlier development sample

The already-running installed Better Spotlight **0.1.0 (build 1)** had these three passive 60-second samples:

| CPU seconds | Endpoint physical footprint | Package-idle wakeups |
|---:|---:|---:|
| 0.00000 | 38.91 MiB | 0 |
| 0.00183 | 38.89 MiB | 0 |
| 0.00059 | 38.89 MiB | 0 |

The older process had different settings and a different usage history. These samples are context, not a before/after optimization claim. Neither version’s idle measurements include search work, helpers, WindowServer, or shared services.

In the original index-only run, the standalone Spotlight.app 1.0 (250.1.12.107) was not resident. The later UI trial above identified the actual Apple host through the working shortcut. No standalone Spotlight-only footprint or physical keypress-to-render measurement is available.

Machine: Apple M1 Pro MacBookPro18,1, macOS 27.2.1 (26B131), AC power, Low Power Mode off. The desktop was in use, not a controlled idle test machine. The installed launcher was reopened after measuring the CI copy.
