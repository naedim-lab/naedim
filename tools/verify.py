#!/usr/bin/env python3
"""Root verification CLI. Prints the exact commands, records outcomes, never flashes."""

import argparse
import json
import math
import os
import shlex
import shutil
import signal
import subprocess
import sys
import threading
import time
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "out"
LOGS = OUT / "logs"
REPORTS = OUT / "reports"
COMPANION = ROOT / "apps/companion"
SYSTEM = ROOT / "tests/system"
APK = COMPANION / "build/app/outputs/flutter-apk/app-debug.apk"


CPP_DIRS = [
    "firmware/libraries",
    "firmware/nano_sensor",
    "firmware/esp32_camera",
    "firmware/test",
    "tests/system",
]
DART_DIRS = ["apps/companion/lib", "apps/companion/test", "apps/companion/tool", "tests/system/test"]


def cpp_sources():
    files = []
    for directory in CPP_DIRS:
        for path in sorted((ROOT / directory).rglob("*")):
            if (
                path.suffix in {".h", ".cpp", ".ino"}
                and not path.name.endswith(".local.h")
                and "build" not in path.relative_to(ROOT).parts
            ):
                files.append(str(path.relative_to(ROOT)))
    return files


def commands(no_sanitizers=False):
    python = sys.executable
    flutter = os.environ.get("FLUTTER", "flutter")
    cxx = os.environ.get("CXX", "c++")
    native_flags = ["-std=c++17", "-O1", "-g", "-Wall", "-Wextra", "-Werror"]
    if not no_sanitizers:
        native_flags += ["-fsanitize=address,undefined", "-fno-omit-frame-pointer"]
    firmware_check = [python, "firmware/scripts/check.py", "nano"]
    if no_sanitizers:
        firmware_check.append("--no-sanitizers")
    dart = os.environ.get("DART", "dart")
    ruff = os.environ.get("RUFF", "ruff")
    clang_format = os.environ.get("CLANG_FORMAT", "clang-format")
    return {
        "dart-format": (ROOT, [dart, "format", "--output=none", "--set-exit-if-changed", *DART_DIRS]),
        "ruff-format": (ROOT, [ruff, "format", "--check"]),
        "ruff-lint": (ROOT, [ruff, "check"]),
        "clang-format": (ROOT, [clang_format, "--dry-run", "-Werror", *cpp_sources()]),
        "repo-lint": (ROOT, [python, "tools/repo_lint.py"]),
        "dart-format-fix": (ROOT, [dart, "format", *DART_DIRS]),
        "ruff-format-fix": (ROOT, [ruff, "format"]),
        "ruff-lint-fix": (ROOT, [ruff, "check", "--fix", "--exit-zero"]),
        "clang-format-fix": (ROOT, [clang_format, "-i", *cpp_sources()]),
        "perception-tools": (ROOT, [python, "-m", "unittest", "discover", "-s", "tools/perception/tests", "-v"]),
        "vision-model": (ROOT, [python, "tools/perception/verify_vision.py"]),
        "pub": (ROOT, [flutter, "pub", "get", "--enforce-lockfile"]),
        "nano": (ROOT, firmware_check),
        "analyze-app": (COMPANION, [flutter, "analyze"]),
        "analyze-system": (SYSTEM, [flutter, "analyze"]),
        "app-tests": (COMPANION, [flutter, "test", "test/core", "test/ui", "--reporter", "expanded"]),
        "bridge-build": (
            ROOT,
            [
                cxx,
                *native_flags,
                "-Ifirmware/libraries/Naedim/src",
                "-Ifirmware/test/nano/stubs",
                "tests/system/firmware_bridge.cpp",
                "-o",
                "out/native/firmware_bridge",
            ],
        ),
        "system": (SYSTEM, [flutter, "test", "--reporter", "expanded"]),
        "screenshots": (COMPANION, [flutter, "test", "test/golden", "--reporter", "expanded"]),
        "arduino": (ROOT, [python, "firmware/scripts/build.py", "--camera"]),
        "android": (COMPANION, [flutter, "build", "apk", "--debug"]),
        "android-copy": (
            ROOT,
            [
                python,
                "-c",
                "import shutil, sys; shutil.copy2(sys.argv[1], sys.argv[2])",
                str(APK.relative_to(ROOT)),
                "out/android/naedim-debug.apk",
            ],
        ),
    }


FORMATTED = ["dart-format", "ruff-format", "ruff-lint", "clang-format"]
LINT = [*FORMATTED, "repo-lint"]

GROUPS = {
    "setup": ["pub"],
    "lint": LINT,
    "format": ["dart-format-fix", "ruff-lint-fix", "ruff-format-fix", "clang-format-fix"],
    "perception": ["perception-tools", "vision-model", "pub", "analyze-app", "app-tests"],
    "firmware": ["nano"],
    "app": ["pub", "analyze-app", "app-tests"],
    "bridge-build": ["bridge-build"],
    "system": ["pub", "analyze-system", "bridge-build", "system"],
    "validate": [
        *LINT,
        "perception-tools",
        "vision-model",
        "pub",
        "nano",
        "analyze-app",
        "analyze-system",
        "app-tests",
        "bridge-build",
        "system",
    ],
    "boards": ["arduino"],
    "targets": ["pub", "arduino", "android", "android-copy"],
    "android": ["pub", "android", "android-copy"],
    "screenshots": ["pub", "screenshots"],
}

DEPENDENCIES = {
    "analyze-app": {"pub"},
    "analyze-system": {"pub"},
    "app-tests": {"pub"},
    "system": {"pub", "bridge-build"},
    "screenshots": {"pub"},
    "android": {"pub"},
    "android-copy": {"android"},
}


def doctor(targets=False):
    required = [
        os.environ.get("CXX", "c++"),
        os.environ.get("FLUTTER", "flutter"),
        os.environ.get("RUFF", "ruff"),
        os.environ.get("CLANG_FORMAT", "clang-format"),
    ]
    if targets:
        required.append(os.environ.get("ARDUINO_CLI", "arduino-cli"))
    missing = []
    print(f"Python: {sys.version.split()[0]} ({sys.executable})")
    for executable in required:
        path = shutil.which(executable)
        print(f"{executable}: {path or 'MISSING'}")
        if not path:
            missing.append(executable)
    print(f"just: {shutil.which('just') or 'optional; use python3 tools/verify.py'}")
    print("No boards needed for validate. targets also needs installed board cores/libraries and Android SDK.")
    if missing:
        print("Enter `nix develop` for host tools, or set FLUTTER/CXX to executable paths.", file=sys.stderr)
    return int(bool(missing) or sys.version_info < (3, 9))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["doctor", *GROUPS])
    parser.add_argument("--targets", action="store_true", help="doctor also checks target build CLIs")
    parser.add_argument("--dry-run", action="store_true", help="print commands without running them")
    parser.add_argument("--keep-going", action="store_true", help="continue independent groups after a failure")
    parser.add_argument("--no-sanitizers", action="store_true", help="explicitly disable native sanitizers")
    parser.add_argument(
        "--timeout", type=float, default=900, help="maximum seconds per stage, including child processes (default: 900)"
    )
    args = parser.parse_args()
    if args.action == "doctor":
        return doctor(args.targets)
    if sys.version_info < (3, 9):  # noqa: UP036
        parser.error("Python 3.9 or newer is required")
    if not math.isfinite(args.timeout) or args.timeout <= 0:
        parser.error("--timeout must be finite and positive")
    catalog = commands(args.no_sanitizers)
    if not args.dry_run:
        for directory in (LOGS, REPORTS, OUT / "native", OUT / "android"):
            directory.mkdir(parents=True, exist_ok=True)
    report = {
        "action": args.action,
        "started": datetime.now(timezone.utc).isoformat(),
        "sanitizers": not args.no_sanitizers,
        "timeout_seconds": args.timeout,
        "steps": [],
    }
    failed = set()
    for name in GROUPS[args.action]:
        cwd, command = catalog[name]
        print(f"\n[{name}] cd {shlex.quote(str(cwd))}\n$ {shlex.join(command)}", flush=True)
        if args.dry_run:
            continue
        if DEPENDENCIES.get(name, set()) & failed:
            failed.add(name)
            report["steps"].append({"name": name, "result": "blocked"})
            print("BLOCKED by a failed prerequisite", flush=True)
            continue
        started = time.monotonic()
        log = LOGS / f"{name}.log"
        code = 1
        expired = threading.Event()
        try:
            with log.open("w") as output:
                with subprocess.Popen(
                    command,
                    cwd=cwd,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT,
                    text=True,
                    bufsize=1,
                    start_new_session=os.name == "posix",
                ) as process:

                    def stop_children(child=process):
                        try:
                            if os.name == "posix":
                                os.killpg(child.pid, signal.SIGKILL)
                            else:
                                child.kill()
                        except ProcessLookupError:
                            pass

                    def deadline(expiration=expired, stop=stop_children):
                        expiration.set()
                        stop()

                    timer = threading.Timer(args.timeout, deadline)
                    timer.daemon = True
                    timer.start()
                    try:
                        for line in process.stdout:
                            print(line, end="", flush=True)
                            output.write(line)
                        code = process.wait()
                    except KeyboardInterrupt:
                        stop_children()
                        process.wait()
                        code = 130
                    finally:
                        timer.cancel()
                        timer.join()
                    if expired.is_set():
                        code = 124
                        message = f"TIMEOUT: {name} exceeded {args.timeout:g} seconds\n"
                        print(message, end="", flush=True)
                        output.write(message)
        except OSError as error:
            message = str(error)
            if isinstance(error, FileNotFoundError):
                message += (
                    "\nHost tools come from the flake: run inside `nix develop` (`nix develop .#firmware` for boards)."
                )
            log.write_text(message + "\n")
            print(message, file=sys.stderr)
        except KeyboardInterrupt:
            code = 130
        report["steps"].append(
            {
                "name": name,
                "command": command,
                "cwd": str(cwd),
                "exit_code": code,
                "seconds": round(time.monotonic() - started, 2),
                "log": str(log.relative_to(ROOT)),
            }
        )
        if code:
            failed.add(name)
            if name in FORMATTED:
                print("Run `just fmt` to apply formatting and safe lint fixes.", flush=True)
            if not args.keep_going or code == 130:
                break
    if args.dry_run:
        return 0
    report["passed"] = not failed
    path = REPORTS / f"{args.action}-report.json"
    path.write_text(json.dumps(report, indent=2) + "\n")
    print(f"\n{'FAIL' if failed else 'PASS'}: {args.action}. Report: {path.relative_to(ROOT)}")
    return int(bool(failed))


if __name__ == "__main__":
    sys.exit(main())
