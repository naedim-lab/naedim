set positional-arguments

default:
    @just --list

doctor *args:
    python3 tools/verify.py doctor "$@"

setup:
    python3 tools/verify.py setup

validate *args:
    python3 tools/verify.py validate "$@"

lint *args:
    python3 tools/verify.py lint "$@"

fmt *args:
    python3 tools/verify.py format "$@"

firmware *args:
    python3 tools/verify.py firmware "$@"

app *args:
    python3 tools/verify.py app "$@"

perception *args:
    python3 tools/verify.py perception "$@"

system *args:
    python3 tools/verify.py system "$@"

alias e2e := system

bridge-build *args:
    python3 tools/verify.py bridge-build "$@"

# Compile board targets without flashing.
boards *args:
    python3 tools/verify.py boards "$@"

# Compile board targets and the Android debug APK.
targets *args:
    python3 tools/verify.py targets "$@"

build-android *args:
    python3 tools/verify.py android "$@"

web port="8787":
    cd apps/companion && flutter run -d web-server --web-port {{port}} -t lib/main_web.dart

screenshots *args:
    python3 tools/verify.py screenshots "$@"

# Run the Arduino build script with its install and toolchain options.
build-arduino *args:
    python3 firmware/scripts/build.py --camera "$@"

bench:
    @cat tests/system/README.md

ports:
    nix develop .#firmware -c arduino-cli board list

# Flash a built Nano profile: original, rev2, vl53l0x, vl53l0x-rev2, simulation-ble or simulation-usb.
flash-nano profile port:
    nix develop .#firmware -c sh -c 'arduino-cli upload -v -p "$1" --fqbn arduino:mbed_nano:nano33ble --input-dir "out/firmware/nano-$2" ${BOSSAC_PATH:+--upload-property path=$BOSSAC_PATH} firmware/nano_sensor' _ {{port}} {{profile}}

# Flash the built ESP32-CAM image. Hold GPIO0 low on boards without auto-reset.
flash-camera port:
    nix develop .#firmware -c arduino-cli upload -v -p {{port}} --fqbn esp32:esp32:esp32cam --input-dir out/firmware/esp32-camera firmware/esp32_camera

monitor port baud="115200":
    nix develop .#firmware -c arduino-cli monitor -p {{port}} -c baudrate={{baud}}

# Build and install a release APK over the existing app.
phone:
    nix develop .#android -c sh -c 'cd apps/companion && flutter build apk --release && adb install -r build/app/outputs/flutter-apk/app-release.apk'
