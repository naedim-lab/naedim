#!/usr/bin/env python3

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--install", action="store_true")
    parser.add_argument("--camera", action="store_true", help="also build the ESP32-CAM companion")
    parser.add_argument(
        "--compiler-path",
        default=os.environ.get("ARDUINO_COMPILER_PATH"),
        help="optional native ARM cross-compiler directory (or ARDUINO_COMPILER_PATH)",
    )
    parser.add_argument(
        "--ctags-path",
        default=os.environ.get("ARDUINO_CTAGS_PATH"),
        help="optional native Arduino ctags directory (or ARDUINO_CTAGS_PATH)",
    )
    args = parser.parse_args()
    cli = [os.environ.get("ARDUINO_CLI", "arduino-cli")]
    if os.environ.get("ARDUINO_CONFIG"):
        cli += ["--config-file", os.environ["ARDUINO_CONFIG"]]

    def run(*command):
        subprocess.run([*cli, *command], check=True)

    if not shutil.which(cli[0]):
        sys.exit(f"{cli[0]} not found. Run inside the firmware shell: nix develop .#firmware -c just boards")

    if args.install:
        if args.camera:
            run(
                "config",
                "add",
                "board_manager.additional_urls",
                "https://espressif.github.io/arduino-esp32/package_esp32_index.json",
            )
        run("core", "update-index")
        run("core", "install", "arduino:mbed_nano@4.6.0")
        run(
            "lib",
            "install",
            "ArduinoBLE@2.1.0",
            "Arduino_LSM9DS1@1.1.1",
            "Arduino_BMI270_BMM150@1.2.4",
            "SparkFun VL53L5CX Arduino Library@1.0.3",
            "VL53L0X@1.3.1",
        )
        if args.camera:
            run("core", "install", "esp32:esp32@3.3.2")
            run("lib", "install", "WebSockets@2.7.1")
    installed = subprocess.run([*cli, "core", "list"], capture_output=True, text=True).stdout
    needed = ["arduino:mbed_nano", *(["esp32:esp32"] if args.camera else [])]
    missing = [core for core in needed if core not in installed]
    if missing:
        sys.exit(
            f"Board cores not installed: {', '.join(missing)}. Install them once with "
            f"python3 firmware/scripts/build.py --install{' --camera' if args.camera else ''}"
        )
    overrides = []
    if args.ctags_path:
        overrides += ["--build-property", "tools.ctags.path=" + args.ctags_path]
    arm_overrides = overrides[:]
    if args.compiler_path:
        arm_overrides += ["--build-property", "compiler.path=" + args.compiler_path.rstrip("/") + "/"]
    variants = {
        "nano-original": "-DCANE_IMU_REV2=0",
        "nano-rev2": "-DCANE_IMU_REV2=1",
        "nano-simulation-ble": "-DCANE_SIMULATION=1",
        "nano-simulation-usb": "-DCANE_SIMULATION=1 -DCANE_ENABLE_BLE=0",
        "nano-vl53l0x": "-DCANE_TOF_VL53L0X=1",
        "nano-vl53l0x-rev2": "-DCANE_TOF_VL53L0X=1 -DCANE_IMU_REV2=1",
    }
    for name, flags in variants.items():
        print("Building", name, flush=True)
        run(
            "compile",
            "--fqbn",
            "arduino:mbed_nano:nano33ble",
            "--libraries",
            str(ROOT / "libraries"),
            "--build-path",
            str(ROOT.parent / "out/firmware" / name),
            *arm_overrides,
            "--build-property",
            "compiler.cpp.extra_flags=" + flags,
            str(ROOT / "nano_sensor"),
        )
    if args.camera:
        print("Building esp32-camera", flush=True)
        run(
            "compile",
            "--fqbn",
            "esp32:esp32:esp32cam",
            "--libraries",
            str(ROOT / "libraries"),
            "--build-path",
            str(ROOT.parent / "out/firmware/esp32-camera"),
            *overrides,
            str(ROOT / "esp32_camera"),
        )


if __name__ == "__main__":
    main()
