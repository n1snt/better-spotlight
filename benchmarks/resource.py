#!/usr/bin/env python3
"""Passively observe the already-running Better Spotlight process."""
import argparse
import importlib.util
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEFAULT_HELPER = HERE / "measure.py"
DEFAULT_BETTER_SPOTLIGHT = Path("/Applications/Better Spotlight.app")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--helper", type=Path, default=DEFAULT_HELPER)
    parser.add_argument("--better-spotlight", type=Path, default=DEFAULT_BETTER_SPOTLIGHT)
    parser.add_argument("--seconds", type=int, default=60)
    parser.add_argument("--repeats", type=int, default=3)
    args = parser.parse_args()
    if args.seconds <= 0 or args.repeats <= 0:
        parser.error("--seconds and --repeats must be positive")

    spec = importlib.util.spec_from_file_location("process_measure", args.helper)
    if not spec or not spec.loader:
        parser.error(f"cannot load measurement helper: {args.helper}")
    helper = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(helper)
    app = args.better_spotlight.resolve()
    for repeat in range(1, args.repeats + 1):
        measurement = helper.measure("idle", app, args.seconds)
        print(json.dumps({"repeat": repeat, "measurement": measurement}))


if __name__ == "__main__":
    main()
