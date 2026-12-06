import csv
import json
import struct
import subprocess
import sys
import tempfile
import unittest
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from capture import Parser, crc16, decode_imu, status_ok
from make_fixture import build
from sweep import FIELDS, MotionAnalyzer, SweepConfig, load_sessions, replay, report
from traces import Trace, demo_trace

TOOLS = Path(__file__).resolve().parents[1]


def run(rows, analyzer=None):
    analyzer = analyzer or MotionAnalyzer()
    states, strokes = [], []
    for row in rows:
        stroke = analyzer.add(row, row["timestamp_ms"])
        states.append(analyzer.state)
        if stroke is not None:
            strokes.append(stroke)
    return analyzer, states, strokes


def majority(states, start, end):
    return Counter(states[start:end]).most_common(1)[0][0]


def write_csv(path, trace, participant="p1"):
    with open(path, "w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=FIELDS)
        writer.writeheader()
        for label, start, end in trace.phases:
            for row in trace.rows[start:end]:
                writer.writerow(
                    {
                        **row,
                        "participant_id": participant,
                        "session_id": f"{label}-{start}",
                        "mag_calibrated": int(row["mag_calibrated"]),
                    }
                )


class SweepTests(unittest.TestCase):
    def test_demo_phases_are_classified(self):
        trace = demo_trace()
        _, states, _ = run(trace.rows)
        want = {
            "stationary": "stationary",
            "sweeping": "sweeping",
            "wide_sweeping": "wideSweeping",
            "handling": "moving",
        }
        for label, _start, end in trace.phases:
            # Check settled states after several strokes.
            self.assertEqual(states[end - 1], want[label], label)
        wide = next(p for p in trace.phases if p[0] == "wide_sweeping")
        self.assertEqual(majority(states, wide[1], wide[2]), "wideSweeping")

    def test_body_turn_cancels_within_a_cycle(self):
        trace = Trace()
        trace.sweep(12, 45, 600, drift_dps=15)
        analyzer, states, strokes = run(trace.rows)
        widths = [s["amplitude_deg"] for s in strokes]
        self.assertGreater(max(widths) - min(widths), 12)
        self.assertAlmostEqual(analyzer.cycle, 45, delta=1)
        self.assertNotIn("wideSweeping", states)

    def test_wide_is_relative_to_the_users_own_width(self):
        trace = Trace()
        trace.sweep(20, 70, 700)
        analyzer, states, _ = run(trace.rows)
        self.assertNotIn("wideSweeping", states)
        self.assertAlmostEqual(analyzer.baseline(), 70, delta=0.5)
        trace.sweep(6, 110, 1000, label="wide_sweeping")
        _, states, _ = run(trace.rows)
        self.assertEqual(states[-1], "wideSweeping")

    def test_absolute_threshold_before_a_baseline(self):
        trace = Trace()
        trace.sweep(6, 120, 1000)
        analyzer, states, _ = run(trace.rows)
        self.assertEqual(states[-1], "wideSweeping")
        trace = Trace()
        trace.sweep(6, 80, 800)
        _, states, _ = run(trace.rows)
        self.assertEqual(states[-1], "sweeping")

    def test_one_lost_packet_is_bridged(self):
        trace = Trace()
        trace.sweep(12, 45, 600)
        settled = len(trace.rows)
        for _ in range(4):
            trace.drop_samples(1)
            trace.sweep(2, 45, 600)
        _, states, strokes = run(trace.rows)
        self.assertEqual(set(states[settled:]), {"sweeping"})
        # Start the trace mid-stroke to exercise partial-stroke handling.
        self.assertTrue(all(abs(s["amplitude_deg"] - 45) < 2 for s in strokes))

    def test_batched_receipt_is_late_not_lost(self):
        for stall, state in ((450, "sweeping"), (550, "unknown")):
            trace = Trace()
            trace.sweep(12, 45, 600)
            trace.t += stall - 40
            trace.sweep(1, 45, 600)
            _, states, _ = run(trace.rows)
            self.assertEqual(states[-1], state, stall)

    def test_repeated_sample_restarts_track(self):
        trace = Trace()
        trace.sweep(12, 45, 600)
        trace.seq -= 1
        trace.sweep(1, 45, 600)
        _, states, _ = run(trace.rows)
        self.assertEqual(states[-1], "unknown")

    def test_two_lost_packets_restart_track_but_keep_baseline(self):
        trace = Trace()
        trace.sweep(12, 45, 600)
        analyzer, _, _ = run(trace.rows)
        baseline = analyzer.baseline()
        self.assertIsNotNone(baseline)
        trace.drop_samples(2)
        trace.sweep(1, 45, 600)
        analyzer, states, _ = run(trace.rows)
        self.assertEqual(states[-1], "unknown")
        self.assertEqual(analyzer.baseline(), baseline)
        analyzer.reset()
        self.assertIsNone(analyzer.baseline())

    def test_receipt_batching_does_not_invent_strokes(self):
        trace = Trace()
        trace.sweep(10, 45, 600)
        rows = [dict(r, timestamp_ms=r["timestamp_ms"] - r["timestamp_ms"] % 120) for r in trace.rows]
        _, states, strokes = run(rows)
        self.assertEqual(states[-1], "sweeping")
        self.assertTrue(all(abs(s["amplitude_deg"] - 45) < 1 for s in strokes))

    def test_still_cane_and_slow_drift(self):
        trace = Trace()
        trace.still(2)
        _, states, _ = run(trace.rows)
        self.assertEqual(states[-1], "stationary")
        # Simulate a slow corner turn with the cane extended.
        trace = Trace()
        trace.sweep(2, 60, 3000, taps=False)
        _, states, strokes = run(trace.rows)
        self.assertNotIn("sweeping", states)

    def test_compass_switch_restarts_track(self):
        trace = Trace()
        trace.sweep(8, 45, 600)
        trace.rows[-1]["mag_calibrated"] = True
        _, states, _ = run(trace.rows)
        self.assertEqual(states[-1], "unknown")

    def test_invalid_numbers_reset(self):
        trace = Trace()
        trace.sweep(8, 45, 600)
        trace.rows[-1]["heading_deg"] = float("nan")
        _, states, _ = run(trace.rows)
        self.assertEqual(states[-1], "unknown")

    def test_committed_parity_contract_matches_python(self):
        """The fixture used by Dart matches Python output."""
        path = TOOLS.parents[1] / "contracts/motion/sweep_parity.json"
        committed = json.loads(path.read_text())
        self.assertTrue(committed["synthetic"])
        self.assertEqual(
            committed,
            json.loads(json.dumps(build())),
            "Sweep rules changed: mirror the change in the phone's lib/core/perception/motion.dart, "
            "then run python3 tools/perception/tests/make_fixture.py",
        )

    def test_capture_reads_the_firmware_wire_fixtures(self):
        """The recorder decodes firmware packets."""
        wire = json.loads((TOOLS.parents[1] / "contracts/protocol/wire_fixtures.json").read_text())
        self.assertTrue(status_ok(bytes(wire["status"])), "capture.py PROTOCOL_VERSION or status length is stale")
        imu = decode_imu(bytes(wire["imu"]))
        self.assertEqual(imu["seq"], 42)
        self.assertEqual((imu["pitch_deg"], imu["roll_deg"], imu["heading_deg"]), (-8, 1.25, 123.45))
        self.assertEqual((imu["ax_g"], imu["ay_g"], imu["az_g"]), (-0.1, 0.2, 1.0))
        self.assertEqual((imu["gyro_dps"], imu["mag_calibrated"]), (12.3, 1))

    def test_replay_report_and_cli(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "sessions.csv"
            write_csv(path, demo_trace())
            result = report(path, SweepConfig())
            self.assertGreater(result["agreement"]["wide_sweeping"], 0.6)
            self.assertGreater(result["agreement"]["handling"], 0.9)
            self.assertAlmostEqual(result["thresholds"]["p1"]["ratio"], 95 / 45, delta=0.1)
            out = Path(d) / "report.json"
            done = subprocess.run(
                [sys.executable, str(TOOLS / "sweep.py"), str(path), "--out", str(out), "--set", "wide_ratio=1.4"],
                capture_output=True,
                text=True,
            )
            self.assertEqual(done.returncode, 0, done.stderr)
            self.assertEqual(json.loads(out.read_text())["config"]["wide_ratio"], 1.4)
            bad = subprocess.run(
                [sys.executable, str(TOOLS / "sweep.py"), str(path), "--set", "nope=1"], capture_output=True, text=True
            )
            self.assertNotEqual(bad.returncode, 0)

    def test_baseline_carries_across_a_participants_sessions(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "sessions.csv"
            trace = Trace()
            trace.sweep(16, 45, 600)
            trace.sweep(8, 80, 800, label="wide_sweeping")
            write_csv(path, trace)
            _, _, sessions = replay(load_sessions(path), SweepConfig())
            # 80° counts as wide only against the learned 45° baseline.
            self.assertGreater(sessions[1]["agreement"], 0.5)

    def test_load_rejects_old_csv_without_heading(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "old.csv"
            path.write_text(
                "participant_id,session_id,timestamp_ms,seq,ax_g,ay_g,az_g,gyro_dps,pitch_deg,roll_deg,label\n"
            )
            with self.assertRaisesRegex(ValueError, "heading_deg"):
                load_sessions(path)


class CaptureTests(unittest.TestCase):
    def test_merge_refuses_simulation_as_real_and_reused_sessions(self):
        with tempfile.TemporaryDirectory() as d:
            source = Path(d) / "one.csv"
            source.write_text(",".join(FIELDS) + "\n")
            source.with_suffix(".metadata.json").write_text(
                json.dumps({"synthetic": True, "participant_id": "p1", "session_id": "s1", "label": "stationary"})
            )
            tool = TOOLS / "merge_sessions.py"
            command = [sys.executable, str(tool), str(source), "--out", str(Path(d) / "merged.csv")]
            result = subprocess.run(command + ["--data-kind", "real"], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("does not match", result.stderr)
            result = subprocess.run(
                [
                    sys.executable,
                    str(tool),
                    str(source),
                    str(source),
                    "--out",
                    str(Path(d) / "merged.csv"),
                    "--data-kind",
                    "synthetic",
                ],
                capture_output=True,
                text=True,
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("already included", result.stderr)

    def test_parser_recovers_crc_and_decodes_protocol(self):
        body = bytes([2, 16]) + struct.pack("<BBhhHhhhH", 9, 1, -800, 0, 35950, 0, 0, 1000, 25)
        frame = b"\xaa\x55" + body + crc16(body).to_bytes(2, "little")
        parser = Parser()
        self.assertEqual(parser.add(frame[:8]), [])
        frames = parser.add(frame[8:])
        imu = decode_imu(frames[0][1])
        self.assertEqual(imu["gyro_dps"], 2.5)
        self.assertEqual(imu["heading_deg"], 359.5)
        self.assertEqual(imu["mag_calibrated"], 1)
        bad = bytearray(frame)
        bad[-1] ^= 1
        self.assertEqual(parser.add(b"noise" + bad + frame), frames)


if __name__ == "__main__":
    unittest.main()
