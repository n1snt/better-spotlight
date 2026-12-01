# Reproducing the Spotlight index comparison

Run in a macOS graphical login session with the Xcode Command Line Tools, Rust, and Python 3 installed:

```sh
python3 benchmarks/index_compare.py --warmups 2 --trials 20
```

The script compiles a transient Rust executable and Swift `NSMetadataQuery` harness into a temporary directory, executes both with the same fixed query terms, validates result paths and prints median/p95 timings. Temporary binaries are removed on exit. It does not launch Spotlight.app, change preferences, or query user documents.

## Workload and timing

The only search scopes are `/Applications` and `/System/Applications`. The five fixed terms are `safari`, `terminal`, `settings`, `messages`, and `photo`; each is matched against application-bundle names. Apple Spotlight uses a `kMDItemContentType == com.apple.application-bundle` predicate plus `kMDItemFSName CONTAINS[cd] term`. Rust compiles the production `src/catalog.rs` into the probe and calls the production `Catalog::matches` implementation on a catalog built from those same two roots. No home Applications folder or other roots are scanned by the Rust probe.

Each implementation runs two warmups and 20 measured searches per term. Rust timing covers `Catalog::matches` on an already-built catalog, including its ranking and sorting. Spotlight timing starts immediately before `NSMetadataQuery.start()` and ends at `NSMetadataQueryDidFinishGathering`; it includes asynchronous query startup and initial gather, but excludes result-path extraction. The same `NSMetadataQuery` object and index remain warm across its stopped/restarted queries. p95 uses nearest rank (19th ordered sample of 20). The script fails if any result path is outside the app roots, any result is not an `.app` bundle, trials are missing, or the two result sets differ for any term/trial.

This is deliberately a comparison of a cached in-memory matcher with the public Apple metadata-index API, not a claim of identical internal work or full user-visible launcher latency. The result is scoped to the existing index state on this Mac; it does not measure index construction, UI opening, or broader document search.

## Better Spotlight process-only idle sample

The idle resource figures in [performance.md](performance.md) were sampled with the [vendored Better Stats resource observer](../benchmarks/measure.py). For 1.0.1, launch a single universal release copy with the launcher and Settings out of view, wait at least ten seconds, and sample its exact bundle path:

```sh
python3 benchmarks/measure.py --self-check
python3 benchmarks/resource.py --better-spotlight "/Applications/Better Spotlight.app" --seconds 30 --repeats 3
```

`resource.py` never launches or closes the app. It reports CPU seconds, endpoint physical footprint, package-idle wakeups, and exact installed bundle identity. These process-only idle values do not include search work or shared system services. Apple Spotlight.app was unavailable for process measurement in this run; see `docs/performance.md`. Do not substitute SystemUIServer or attribute shared Spotlight daemons to a search session.

## Launcher UI protocol

In a graphical login with Accessibility and keyboard-event posting allowed, dismiss the search panel and give only the launcher under test ⌘ Space. Leave Safari searchable in both. Compile the same observer for both runs:

```sh
xcrun swiftc -O benchmarks/launcher_ax.swift -o target/launcher-ax
target/launcher-ax local.better-spotlight 20
# Quit Better Spotlight, enable Apple's "Show Spotlight search", then:
target/launcher-ax com.apple.campo 20
```

Use the actual Apple UI owner on the OS under test; the bundle ID above was verified on 27.2.1. Restore the original shortcut and reopen the previous launcher afterwards. The harness does not change preferences, type into arbitrary windows on timeout, read screen pixels or launch a search result.

The observer waits for a new, nontransparent on-screen window of the target PID and that process's empty focused field. It posts `saf` as one synthetic input, then looks for the echoed query and an exact `Safari` or `Safari.app` static text in that window's accessible tree, excluding editable fields and inline text areas. It clears the field, waits 250 ms, toggles the panel closed and settles for 750 ms. The polling delay is 4 ms plus AX traversal and WindowServer enumeration. One warmup is discarded. Report each of the three intervals independently; p95 is nearest rank.

The retained Apple run preceded the retained Better Spotlight run. This was a warm working desktop, not a double-blind alternating study, and uses the installed Better Spotlight 0.1.0 bundle, not the separately profiled 1.0.1 CI artifact. Pilot runs with old result labels or an incomplete dismissal were discarded. The original shortcut preference was restored and checked after measurement.
