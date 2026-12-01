#!/usr/bin/env python3
"""Compare warm app-name lookups in the production Catalog and Spotlight index."""
import argparse
import json
import math
from pathlib import Path
import statistics
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent.parent
QUERIES = ("safari", "terminal", "settings", "messages", "photo")
SCOPES = ("/Applications", "/System/Applications")


def run(command, cwd=ROOT):
    return subprocess.run(command, cwd=cwd, check=True, text=True, capture_output=True)


def records(stdout):
    return [json.loads(line) for line in stdout.splitlines() if line.startswith("{")]


def check_rows(rows, trials, label):
    expected = {(query, trial) for query in QUERIES for trial in range(trials)}
    actual = {(row["query"], row["trial"]) for row in rows}
    if actual != expected or len(rows) != len(expected):
        raise RuntimeError(f"{label}: incomplete or duplicate trials")
    for row in rows:
        for path in row["paths"]:
            if not path.endswith(".app") or not any(path.startswith(root + "/") for root in SCOPES):
                raise RuntimeError(f"{label}: out-of-scope result {path!r}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--warmups", type=int, default=2)
    parser.add_argument("--trials", type=int, default=20)
    args = parser.parse_args()
    if args.warmups <= 0 or args.trials <= 0:
        parser.error("--warmups and --trials must be positive")

    with tempfile.TemporaryDirectory(prefix="spotlight-catalog-bench-") as temp:
        rust = Path(temp) / "catalog-index"
        swift = Path(temp) / "spotlight-index"
        run(["rustc", "--edition=2024", str(ROOT / "benchmarks/catalog_index.rs"), "-O", "-o", str(rust)])
        run(["swiftc", "-O", str(ROOT / "benchmarks/spotlight_index.swift"), "-o", str(swift)])
        catalog = records(run([str(rust), str(args.warmups), str(args.trials), *QUERIES]).stdout)
        spotlight = records(run([str(swift), str(args.warmups), str(args.trials), *QUERIES]).stdout)

    check_rows(catalog, args.trials, "Catalog")
    check_rows(spotlight, args.trials, "Spotlight")
    catalog_by_trial = {(row["query"], row["trial"]): set(row["paths"]) for row in catalog}
    spotlight_by_trial = {(row["query"], row["trial"]): set(row["paths"]) for row in spotlight}
    for key in catalog_by_trial:
        if catalog_by_trial[key] != spotlight_by_trial[key]:
            only_catalog = sorted(catalog_by_trial[key] - spotlight_by_trial[key])
            only_spotlight = sorted(spotlight_by_trial[key] - catalog_by_trial[key])
            raise RuntimeError(f"{key} result mismatch; Catalog-only={only_catalog}, Spotlight-only={only_spotlight}")

    print(f"Verified identical result paths for {len(QUERIES)} queries × {args.trials} warm trials.")
    print("Scope: /Applications and /System/Applications; app bundles only.")
    print("Median query time (ms); Spotlight includes asynchronous query gather, Catalog is cached in-memory search:")
    for query in QUERIES:
        values = {
            "Catalog": sorted(r["elapsed_ns"] / 1e6 for r in catalog if r["query"] == query),
            "Spotlight": sorted(r["elapsed_ns"] / 1e6 for r in spotlight if r["query"] == query),
        }
        count = len(catalog_by_trial[(query, 0)])
        p95 = lambda samples: samples[math.ceil(0.95 * len(samples)) - 1]
        print(f"{query!r}: {count} matches; "
              f"Catalog median/p95 {statistics.median(values['Catalog']):.4f}/{p95(values['Catalog']):.4f} ms; "
              f"Spotlight median/p95 {statistics.median(values['Spotlight']):.4f}/{p95(values['Spotlight']):.4f} ms")
    print("Verified results:")
    for query in QUERIES:
        paths = sorted(catalog_by_trial[(query, 0)])
        print(f"{query!r}: {json.dumps(paths, ensure_ascii=False)}")


if __name__ == "__main__":
    main()
