#!/usr/bin/env python3
"""Rule-based cane motion classifier and a replay tool for recorded sessions.

This is the reference copy of apps/companion/lib/core/perception/motion.dart.
No model is trained. The rules track the sweep angle (the board's fused
heading), find turning points with a hysteresis filter, and compare each
sweep cycle's width with the user's own usual width. Replaying labelled
recordings shows how well the thresholds fit; `--set name=value` tries others.
"""

import argparse
import csv
import json
import math
import statistics
from dataclasses import asdict, dataclass, fields, replace
from pathlib import Path

FIELDS = [
    "participant_id",
    "session_id",
    "timestamp_ms",
    "seq",
    "ax_g",
    "ay_g",
    "az_g",
    "gyro_dps",
    "pitch_deg",
    "roll_deg",
    "heading_deg",
    "mag_calibrated",
    "label",
]
LABELS = {"stationary": "stationary", "sweeping": "sweeping", "wide_sweeping": "wideSweeping", "handling": "moving"}
STATES = ["unknown", "stationary", "moving", "sweeping", "wideSweeping"]


@dataclass(frozen=True)
class SweepConfig:
    reversal_deg: float = 8
    min_stroke_deg: float = 15
    min_stroke_ms: float = 250
    max_stroke_ms: float = 2500
    max_gap_ms: float = 500
    max_lost_samples: int = 1
    baseline_strokes: int = 30
    min_baseline_strokes: int = 6
    min_baseline_deg: float = 20
    max_baseline_deg: float = 90
    wide_ratio: float = 1.5
    wide_extra_deg: float = 15
    wide_absolute_deg: float = 100
    stay_wide_fraction: float = 0.85
    enter_wide_cycles: int = 2
    exit_wide_cycles: int = 2
    still_gyro_dps: float = 4
    still_accel_band_g: float = 0.08
    still_samples: int = 25
    warmup_samples: int = 25


def wrap(deg):
    return (deg + 540) % 360 - 180


class MotionAnalyzer:
    """Same rules and the same order of floating point operations as Dart."""

    def __init__(self, config=None):
        self.config = config or SweepConfig()
        self.widths = []
        self.reset_track()

    def reset_track(self):
        self.last_at = self.last_seq = self.last_calibrated = self.last_heading = None
        self.samples = self.still = 0
        self.yaw = 0.0
        self.dir = 0
        self.hi = self.lo = self.ext = self.turn = None
        self.turn_is_real = False
        self.peak_accel = 0.0
        self.strokes = []
        self.state = "unknown"
        self.end_sweep()

    def reset(self):
        self.reset_track()
        self.widths = []

    def learn(self, width):
        self.widths = (self.widths + [width])[-self.config.baseline_strokes :]

    def end_sweep(self):
        self.sweeping = self.wide = False
        self.prev_width = self.cycle = None
        self.wide_run = self.normal_run = 0

    def baseline(self):
        c = self.config
        if len(self.widths) < c.min_baseline_strokes:
            return None
        return min(max(statistics.median(self.widths), c.min_baseline_deg), c.max_baseline_deg)

    def wide_threshold(self, staying=False):
        c = self.config
        base = self.baseline()
        threshold = (
            c.wide_absolute_deg
            if base is None
            else min(c.wide_absolute_deg, max(base * c.wide_ratio, base + c.wide_extra_deg))
        )
        return threshold * c.stay_wide_fraction if staying else threshold

    def add(self, s, now):
        c = self.config
        a = math.sqrt(s["ax_g"] * s["ax_g"] + s["ay_g"] * s["ay_g"] + s["az_g"] * s["az_g"])
        if (
            not math.isfinite(a)
            or not math.isfinite(s["gyro_dps"])
            or s["gyro_dps"] < 0
            or not math.isfinite(s["heading_deg"])
        ):
            self.reset_track()
            return None
        if self.last_at is not None:
            lost = (int(s["seq"]) - self.last_seq) % 256 - 1
            if (
                now < self.last_at
                or now - self.last_at > c.max_gap_ms
                or lost < 0
                or lost > c.max_lost_samples
                or bool(s["mag_calibrated"]) != self.last_calibrated
            ):
                self.reset_track()
        self.yaw = 0.0 if self.last_heading is None else self.yaw + wrap(s["heading_deg"] - self.last_heading)
        self.last_heading = s["heading_deg"]
        self.last_at = now
        self.last_seq = int(s["seq"])
        self.last_calibrated = bool(s["mag_calibrated"])
        self.samples += 1
        self.peak_accel = max(self.peak_accel, a)
        still = s["gyro_dps"] < c.still_gyro_dps and abs(a - 1) < c.still_accel_band_g
        self.still = self.still + 1 if still else 0

        stroke = self.track(now)
        if stroke is not None:
            self.classify(stroke)
        if self.sweeping and (self.turn is None or now - self.turn[1] > c.max_stroke_ms):
            self.end_sweep()
        if self.still >= c.still_samples:
            self.end_sweep()
            self.state = "stationary"
        elif self.sweeping:
            self.state = "wideSweeping" if self.wide else "sweeping"
        else:
            self.state = "moving" if self.samples >= c.warmup_samples else "unknown"
        return stroke

    def track(self, now):
        c = self.config
        here = (self.yaw, now)
        if self.dir == 0:
            if self.hi is None:
                self.hi = self.lo = here
            if self.yaw - self.lo[0] >= c.reversal_deg:
                self.dir, self.turn, self.ext = 1, self.lo, here
            elif self.hi[0] - self.yaw >= c.reversal_deg:
                self.dir, self.turn, self.ext = -1, self.hi, here
            else:
                if self.yaw > self.hi[0]:
                    self.hi = here
                if self.yaw < self.lo[0]:
                    self.lo = here
            return None
        ext = self.ext
        if (self.yaw - ext[0]) * self.dir >= 0:
            self.ext = here
            return None
        if (ext[0] - self.yaw) * self.dir < c.reversal_deg:
            return None
        start = self.turn
        width = abs(ext[0] - start[0])
        ms = ext[1] - start[1]
        stroke = {
            "ended_at_ms": ext[1],
            "amplitude_deg": width,
            "duration_ms": ms,
            "direction": self.dir,
            "peak_accel_g": self.peak_accel,
            "valid": width >= c.min_stroke_deg and c.min_stroke_ms <= ms <= c.max_stroke_ms,
        }
        real = self.turn_is_real
        self.turn_is_real = True
        self.turn, self.ext, self.dir, self.peak_accel = ext, here, -self.dir, 0.0
        if not real:
            return None
        self.strokes = (self.strokes + [stroke])[-16:]
        return stroke

    def classify(self, stroke):
        c = self.config
        if not stroke["valid"]:
            self.end_sweep()
            return
        previous = self.prev_width
        threshold = self.wide_threshold(staying=self.wide)
        self.prev_width = stroke["amplitude_deg"]
        if previous is None:
            return
        if not self.sweeping:
            self.learn(previous)
        self.learn(stroke["amplitude_deg"])
        self.cycle = (previous + stroke["amplitude_deg"]) / 2
        if self.cycle >= threshold:
            self.wide_run, self.normal_run = self.wide_run + 1, 0
        else:
            self.normal_run, self.wide_run = self.normal_run + 1, 0
        self.sweeping = True
        if self.wide and self.normal_run >= c.exit_wide_cycles:
            self.wide = False
        if not self.wide and self.wide_run >= c.enter_wide_cycles:
            self.wide = True


def load_sessions(path):
    sessions = {}
    with open(path, newline="") as f:
        reader = csv.DictReader(f)
        if not set(FIELDS).issubset(reader.fieldnames or []):
            raise ValueError("CSV requires columns: " + ",".join(FIELDS))
        for line, raw in enumerate(reader, 2):
            if not raw["participant_id"].strip() or not raw["session_id"].strip():
                raise ValueError(f"line {line}: participant and session IDs are required")
            if raw["label"] not in LABELS:
                raise ValueError(f"line {line}: label must be one of {sorted(LABELS)}")
            row = {
                "participant_id": raw["participant_id"],
                "session_id": raw["session_id"],
                "label": raw["label"],
                "mag_calibrated": raw["mag_calibrated"] in ("1", "true", "True"),
            }
            for k in (
                "timestamp_ms",
                "seq",
                "ax_g",
                "ay_g",
                "az_g",
                "gyro_dps",
                "pitch_deg",
                "roll_deg",
                "heading_deg",
            ):
                row[k] = float(raw[k])
            if row["seq"] != int(row["seq"]) or not 0 <= row["seq"] <= 255:
                raise ValueError(f"line {line}: seq must be an integer in 0..255")
            sessions.setdefault((row["participant_id"], row["session_id"]), []).append(row)
    if not sessions:
        raise ValueError("No rows")
    return sessions


def replay(sessions, config):
    analyzers = {}
    confusion = {label: {s: 0 for s in STATES} for label in LABELS}
    strokes = []
    per_session = []
    for (participant, session), rows in sessions.items():
        analyzer = analyzers.setdefault(participant, MotionAnalyzer(config))
        analyzer.reset_track()
        counts = {s: 0 for s in STATES}
        for row in rows:
            stroke = analyzer.add(row, row["timestamp_ms"])
            counts[analyzer.state] += 1
            confusion[row["label"]][analyzer.state] += 1
            if stroke is not None:
                strokes.append((participant, row["label"], stroke))
        label = rows[0]["label"]
        known = sum(v for k, v in counts.items() if k != "unknown")
        per_session.append(
            {
                "participant": participant,
                "session": session,
                "label": label,
                "samples": len(rows),
                "states": counts,
                "agreement": counts[LABELS[label]] / known if known else None,
                "baseline_after_deg": analyzer.baseline(),
            }
        )
    return confusion, strokes, per_session


def describe(values):
    if not values:
        return None
    q = statistics.quantiles(values, n=4) if len(values) > 1 else [values[0]] * 3
    return {
        "n": len(values),
        "median": statistics.median(values),
        "p25": q[0],
        "p75": q[2],
        "min": min(values),
        "max": max(values),
    }


def widths(strokes, label, participant=None):
    return [s["amplitude_deg"] for p, lab, s in strokes if lab == label and s["valid"] and participant in (None, p)]


def suggest(strokes):
    out = {}
    for participant in sorted({p for p, _, _ in strokes}):
        normal = widths(strokes, "sweeping", participant)
        wide = widths(strokes, "wide_sweeping", participant)
        if normal and wide:
            out[participant] = {
                "usual_median_deg": statistics.median(normal),
                "wide_median_deg": statistics.median(wide),
                "ratio": statistics.median(wide) / statistics.median(normal),
            }
    if out:
        ratios = sorted(v["ratio"] for v in out.values())
        out["note"] = (
            f"wide_ratio {SweepConfig().wide_ratio} must sit between 1 and the smallest"
            f" observed ratio {ratios[0]:.2f}; usual strokes reach about"
            " 1.2x their median during normal walking."
        )
    return out


def report(path, config):
    sessions = load_sessions(path)
    confusion, strokes, per_session = replay(sessions, config)
    agreement = {}
    for label, row in confusion.items():
        known = sum(v for k, v in row.items() if k != "unknown")
        agreement[label] = row[LABELS[label]] / known if known else None
    return {
        "config": asdict(config),
        "confusion": confusion,
        "agreement": agreement,
        "strokes": {label: stroke_summary([s for _, lab, s in strokes if lab == label]) for label in LABELS},
        "sessions": per_session,
        "thresholds": suggest(strokes),
        "note": "Sample counts within a session are correlated. Read per-session agreement too.",
    }


def stroke_summary(strokes):
    valid = [s for s in strokes if s["valid"]]
    return {key: describe([s[key] for s in valid]) for key in ("amplitude_deg", "duration_ms", "peak_accel_g")} | {
        "invalid": len(strokes) - len(valid)
    }


def parse_overrides(pairs):
    kinds = {f.name: f.type for f in fields(SweepConfig)}
    out = {}
    for pair in pairs:
        name, _, value = pair.partition("=")
        if name not in kinds or not value:
            raise ValueError(f"--set expects one of {sorted(kinds)} as name=value")
        out[name] = int(value) if kinds[name] is int else float(value)
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("csv", type=Path)
    p.add_argument("--out", type=Path)
    p.add_argument(
        "--set",
        action="append",
        default=[],
        metavar="NAME=VALUE",
        help="override a threshold, e.g. --set wide_ratio=1.4",
    )
    args = p.parse_args()
    try:
        config = replace(SweepConfig(), **parse_overrides(args.set))
        result = report(args.csv, config)
    except (ValueError, KeyError) as e:
        p.error(str(e))
    text = json.dumps(result, indent=2, allow_nan=False) + "\n"
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(text)
    print(json.dumps({"agreement": result["agreement"], "thresholds": result["thresholds"]}, indent=2))


if __name__ == "__main__":
    main()
