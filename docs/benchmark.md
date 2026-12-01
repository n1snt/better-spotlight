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
