<p align="center">
  <img src="./apps/companion/web/icons/Icon-192.png" width="80" height="80" alt="Naedim icon" />
</p>

<h1 align="center">Naedim</h1>

<p align="center">Cost-effective smart white cane for blind and low-vision walkers.</p>

<p align="center"><strong>Experimental prototype - not a certified mobility aid.</strong></p>

<p align="center">
  <img src="./docs/demo/hero.webp" width="100%" alt="Naedim companion app showing Path clear, Warning for a bicycle on the left, and Stop for a drop-off ahead." />
</p>

> Naedim is a result of the term project for _Introduction to IoT and Edge Computing_ at Inha University.

Two small boards on the cane connect to a phone. The phone detects obstacles locally, vibrates a three-motor pad on the handle, and speaks short alerts.

## Demo

https://github.com/user-attachments/assets/0fe0c985-6cf3-4611-b8d4-0f0555e95466

## What you get

- **Depth, motion, and vision.** A Nano 33 BLE streams close-range distance and motion over Bluetooth while an ESP32-CAM streams video over Wi-Fi.
- **Directional haptics.** Three handle motors signal left, center, and right obstacles and stop on their own if the phone disconnects.
- **On-device detection and speech.** Sidewalk and indoor vision, sweep look-ahead, fall/SOS countdowns, and English or Korean voice alerts all run locally.
- **Fails loud.** Losing either board keeps the other guiding, and any sensor or radio loss is announced instead of shown as clear.

## Run it

Naedim uses [Nix](https://nixos.org/) with flakes for its toolchains.

### Without hardware

Start the dev shell, fetch dependencies, and run the full host check suite:

```sh
nix develop
just setup
just validate
```

Run `just web` to try the app in a browser with the built-in simulated cane.

### On the boards and phone

Copy [`CameraConfig.example.h`](./firmware/esp32_camera/CameraConfig.example.h) to `firmware/esp32_camera/CameraConfig.local.h` and fill in your Wi-Fi credentials. Then install the Arduino cores once, build, and flash:

```sh
nix develop .#firmware -c python3 firmware/scripts/build.py --install --camera
nix develop .#firmware -c just boards
just ports
just flash-nano vl53l0x-rev2 /dev/cu.usbmodemXXXX
just flash-camera /dev/cu.usbserial-XXXX
just phone
```

## Documentation

- [Hardware & wiring](./firmware/HARDWARE.md): Pinouts, motor driver wiring, mounting, and bring-up checks
- [Wire protocol](./contracts/protocol/PROTOCOL.md): BLE, Wi-Fi WebSocket, and USB packet formats
