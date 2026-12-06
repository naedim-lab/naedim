"""Deterministic synthetic IMU fixtures."""

import math

STEP_MS = 40


def _sample(t, seq, heading, gyro, accel=(0.0, -0.139, 0.99), mag=False):
    return {
        "timestamp_ms": t,
        "seq": seq % 256,
        "heading_deg": round(heading % 360, 2) % 360,
        "mag_calibrated": mag,
        "ax_g": round(accel[0], 3),
        "ay_g": round(accel[1], 3),
        "az_g": round(accel[2], 3),
        "gyro_dps": round(gyro, 1),
        "pitch_deg": -8.0,
        "roll_deg": 0.0,
    }


class Trace:
    def __init__(self, heading=350.0):
        self.rows = []
        self.phases = []
        self.t = 0
        self.seq = 0
        self.heading = heading

    def _emit(self, heading, gyro, accel=(0.0, -0.139, 0.99), label=None):
        self.rows.append(dict(_sample(self.t, self.seq, heading, gyro, accel), label=label))
        self.heading = heading
        self.t += STEP_MS
        self.seq += 1

    def still(self, seconds, label="stationary"):
        start = len(self.rows)
        for _ in range(round(seconds * 1000 / STEP_MS)):
            self._emit(self.heading, 1.0, label=label)
        self.phases.append((label, start, len(self.rows)))

    def sweep(self, strokes, width_deg, stroke_ms, drift_dps=0.0, label="sweeping", taps=True):
        """Cosine strokes with an optional steady turn."""
        start = len(self.rows)
        centre = self.heading
        n = round(strokes * stroke_ms / STEP_MS)
        for i in range(1, n + 1):
            phase = math.pi * i * STEP_MS / stroke_ms
            heading = centre + drift_dps * i * STEP_MS / 1000 - width_deg / 2 * math.cos(phase) + width_deg / 2
            rate = abs(width_deg / 2 * math.sin(phase) * math.pi * 1000 / stroke_ms + drift_dps)
            at_end = taps and (i * STEP_MS) % stroke_ms < STEP_MS
            accel = (0.0, -0.139, 2.4 if at_end else 0.99)
            self._emit(heading, rate, accel, label=label)
        self.phases.append((label, start, len(self.rows)))

    def handle(self, seconds, label="handling"):
        """Short, erratic rotations like picking up the cane."""
        start = len(self.rows)
        state = 12345
        for _ in range(round(seconds * 1000 / STEP_MS)):
            state = (1103515245 * state + 12345) % 2**31
            step = (state % 41) - 20
            self._emit(self.heading + step, 150 + abs(step) * 10, (0.4, 0.3, 1.3), label=label)
        self.phases.append((label, start, len(self.rows)))

    def drop_samples(self, count):
        self.seq += count
        self.t += count * STEP_MS


def demo_trace():
    """Exercises every motion state, heading wrap, and packet loss."""
    trace = Trace()
    trace.still(2)
    trace.sweep(16, 45, 600, drift_dps=6)
    trace.sweep(10, 95, 900, label="wide_sweeping")
    trace.sweep(6, 45, 600)
    trace.drop_samples(1)
    trace.sweep(6, 45, 600)
    trace.drop_samples(2)
    trace.sweep(8, 45, 600)
    trace.handle(3)
    trace.still(2)
    return trace
