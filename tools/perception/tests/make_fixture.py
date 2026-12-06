"""Regenerate contracts/motion/sweep_parity.json from tools/perception/sweep.py.

Run explicitly after changing the rules; verification never rewrites it.
"""

import json
import sys
from dataclasses import asdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from sweep import MotionAnalyzer, SweepConfig
from traces import demo_trace

contract = Path(__file__).resolve().parents[3] / "contracts/motion/sweep_parity.json"


def expected(rows):
    analyzer = MotionAnalyzer()
    states, strokes = [], []
    for row in rows:
        stroke = analyzer.add(row, row["timestamp_ms"])
        states.append(analyzer.state)
        if stroke is not None:
            strokes.append({"sample": len(states) - 1, **stroke})
    return {"states": states, "strokes": strokes, "final_baseline_deg": analyzer.baseline()}


def build():
    trace = demo_trace()
    rows = [{k: v for k, v in r.items() if k != "label"} for r in trace.rows]
    return {
        "synthetic": True,
        "note": "Software parity only. Not a recording of a real cane.",
        "config": asdict(SweepConfig()),
        "rows": rows,
        "phases": [{"label": label, "start": start, "end": end} for label, start, end in trace.phases],
        **expected(rows),
    }


if __name__ == "__main__":
    contract.write_text(json.dumps(build(), indent=1) + "\n")
    print(f"wrote {contract}")
