#!/usr/bin/env python3
"""Read Nano USB IMU/ToF without sending motor commands. Requires pyserial."""

import argparse
import csv
import json
import struct
import time
from pathlib import Path

from sweep import FIELDS, LABELS

# Byte 0 of every status report (contracts/protocol/PROTOCOL.md).
PROTOCOL_VERSION = 3


def crc16(data):
    crc = 0xFFFF
    for byte in data:
        crc ^= byte << 8
        for _ in range(8):
            crc = ((crc << 1) ^ (0x1021 if crc & 0x8000 else 0)) & 0xFFFF
    return crc


class Parser:
    def __init__(self):
        self.buf = bytearray()

    def add(self, data):
        self.buf.extend(data)
        frames = []
        while len(self.buf) >= 4:
            pos = self.buf.find(b"\xaa\x55")
            if pos < 0:
                self.buf[:] = self.buf[-1:] if self.buf[-1] == 0xAA else b""
                break
            del self.buf[:pos]
            if len(self.buf) < 4:
                break
            length = self.buf[3]
            if length > 20:
                del self.buf[0]
                continue
            total = length + 6
            if len(self.buf) < total:
                break
            payload = self.buf[2 : 4 + length]
            crc = int.from_bytes(self.buf[4 + length : total], "little")
            if crc16(payload) != crc:
                del self.buf[0]
                continue
            frames.append((self.buf[2], bytes(self.buf[4 : 4 + length])))
            del self.buf[:total]
        return frames


def status_ok(data):
    return len(data) == 12 and data[0] == PROTOCOL_VERSION


def decode_imu(data):
    if len(data) != 16:
        raise ValueError("IMU packet must be 16 bytes")
    seq, flags, pitch, roll, heading, ax, ay, az, gyro = struct.unpack("<BBhhHhhhH", data)
    if heading >= 36000:
        raise ValueError("Invalid IMU heading")
    return {
        "seq": seq,
        "ax_g": ax / 1000,
        "ay_g": ay / 1000,
        "az_g": az / 1000,
        "gyro_dps": gyro / 10,
        "pitch_deg": pitch / 100,
        "roll_deg": roll / 100,
        "heading_deg": heading / 100,
        "mag_calibrated": flags & 1,
    }


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--port", required=True)
    p.add_argument("--participant", required=True)
    p.add_argument("--session", required=True)
    p.add_argument("--label", choices=sorted(LABELS), required=True)
    p.add_argument("--seconds", type=float, default=30)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--allow-simulation", action="store_true")
    args = p.parse_args()
    if not 0 < args.seconds <= 3600:
        p.error("seconds must be in 0..3600")
    try:
        import serial
    except ImportError:
        p.error("Install pyserial in a virtual environment: python -m pip install pyserial==3.5")
    args.out.parent.mkdir(parents=True, exist_ok=True)
    parser = Parser()
    count = 0
    status_seen = False
    simulation = None
    start = time.monotonic()
    with (
        serial.Serial(args.port, 115200, timeout=0.1) as port,
        args.out.open("x", newline="") as f,
        args.out.with_suffix(".raw.jsonl").open("x") as raw,
    ):
        writer = csv.DictWriter(f, fieldnames=FIELDS)
        writer.writeheader()
        while time.monotonic() - start < args.seconds:
            for kind, data in parser.add(port.read(1)):
                at = (time.monotonic() - start) * 1000
                raw.write(json.dumps({"timestamp_ms": at, "type": kind, "payload_hex": data.hex()}) + "\n")
                if kind == 3:
                    status_seen = status_ok(data)
                if kind == 4 and len(data) == 20 and data[0] == 1:
                    simulation = bool(data[1])
                    if simulation and not args.allow_simulation:
                        p.error("Firmware reports simulation. Use --allow-simulation for software checks only.")
                if kind == 2 and status_seen and simulation is not None:
                    writer.writerow(
                        {
                            **decode_imu(data),
                            "participant_id": args.participant,
                            "session_id": args.session,
                            "timestamp_ms": at,
                            "label": args.label,
                        }
                    )
                    count += 1
    args.out.with_suffix(".metadata.json").write_text(
        json.dumps(
            {
                "participant_id": args.participant,
                "session_id": args.session,
                "label": args.label,
                "samples": count,
                "synthetic": simulation,
                "clock": "host_receipt_monotonic",
                "note": "No capture timestamp in IMU protocol. Keep acquisition jitter low.",
            },
            indent=2,
        )
        + "\n"
    )
    print(f"{count} IMU samples; raw ToF/status/diagnostics: {args.out.with_suffix('.raw.jsonl')}")
    if count == 0:
        p.error("No IMU samples with protocol 2 status and diagnostic source confirmation")


if __name__ == "__main__":
    main()
