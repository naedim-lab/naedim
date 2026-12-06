#!/usr/bin/env python3
"""Merge captured sessions, refusing mixed real/simulation sources or reused session IDs."""

import argparse
import csv
import json
from pathlib import Path

from sweep import FIELDS


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("sessions", nargs="+", type=Path)
    p.add_argument("--out", required=True, type=Path)
    p.add_argument("--data-kind", choices=["real", "synthetic"], required=True)
    args = p.parse_args()
    rows = []
    seen = set()
    for path in args.sessions:
        meta = json.loads(path.with_suffix(".metadata.json").read_text())
        if meta.get("synthetic") is not (args.data_kind == "synthetic"):
            p.error(f"{path}: source is unconfirmed or does not match --data-kind")
        key = (meta["participant_id"], meta["session_id"])
        if key in seen:
            p.error(f"{path}: participant/session already included; use a unique session ID per capture")
        seen.add(key)
        with path.open(newline="") as f:
            reader = csv.DictReader(f)
            if reader.fieldnames != FIELDS:
                p.error(f"{path}: unsupported CSV header")
            session_rows = list(reader)
            if any((r["participant_id"], r["session_id"]) != key or r["label"] != meta["label"] for r in session_rows):
                p.error(f"{path}: rows disagree with capture metadata")
            rows.extend(session_rows)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with args.out.open("x", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerows(rows)
    print(f"{len(rows)} samples from {len(seen)} sessions -> {args.out}")


if __name__ == "__main__":
    main()
