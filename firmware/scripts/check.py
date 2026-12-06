#!/usr/bin/env python3
"""Host checks for all firmware. No board or Arduino core needed.

Compiles the Naedim library, the actual nano_sensor.ino loop and its BLE
variant natively against firmware/test/nano/stubs. The C++ wire output must
equal contracts/protocol/wire_fixtures.json.

Binaries and traces go to out/native/. Exits non-zero on the first failure.
"""

import argparse
import json
import os
import subprocess
from pathlib import Path

FIRMWARE = Path(__file__).resolve().parents[1]
ROOT = FIRMWARE.parent
WIRE_FIXTURES = ROOT / "contracts/protocol/wire_fixtures.json"


def nano(sanitize, update_fixtures):
    tests = FIRMWARE / "test/nano"
    build = ROOT / "out/native/nano"
    build.mkdir(parents=True, exist_ok=True)
    flags = ["-std=c++17", "-O1", "-g", "-Wall", "-Wextra", "-Werror", "-I" + str(FIRMWARE / "libraries/Naedim/src")]
    if sanitize:
        flags += ["-fsanitize=address,undefined", "-fno-omit-frame-pointer"]
    for name in ["core_tests", "sketch_tests", "ble_sketch_tests"]:
        command = [
            os.environ.get("CXX", "c++"),
            *flags,
            "-I" + str(tests / "stubs"),
            str(tests / (name + ".cpp")),
            "-o",
            str(build / name),
        ]
        subprocess.run(command, check=True)
        run = [str(build / name)]
        if name == "sketch_tests":
            run.append(str(build / "simulation.csv"))
        subprocess.run(run, check=True)
    actual = json.loads(subprocess.check_output([str(build / "core_tests"), "--fixtures"], text=True))
    rendered = json.dumps(actual, indent=2) + "\n"
    (build / "protocol-fixtures.json").write_text(rendered)
    if update_fixtures:
        WIRE_FIXTURES.write_text(rendered)
        print("Updated", WIRE_FIXTURES.relative_to(ROOT), "- review the diff and the phone parity tests")
    elif actual != json.loads(WIRE_FIXTURES.read_text()):
        raise RuntimeError(
            f"C++ wire output differs from {WIRE_FIXTURES.relative_to(ROOT)}; "
            f"compare {build / 'protocol-fixtures.json'}. If the change is "
            "intended, rerun with --update-wire-fixtures and update the phone."
        )
    print("Simulation trace:", build / "simulation.csv")
    print("C++ protocol fixtures:", build / "protocol-fixtures.json")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    # Accept the former suite name so `check.py nano` keeps working.
    parser.add_argument("suite", nargs="?", choices=["nano"], default="nano")
    parser.add_argument("--no-sanitizers", action="store_true")
    parser.add_argument(
        "--update-wire-fixtures",
        action="store_true",
        help="rewrite contracts/protocol/wire_fixtures.json from the C++ output",
    )
    args = parser.parse_args()
    nano(not args.no_sanitizers, args.update_wire_fixtures)


if __name__ == "__main__":
    main()
