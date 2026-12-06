# System tests & bench

Cross-component tests run compiled C++ firmware against the real Dart links and guidance engine (does not cover FreeRTOS, camera capture, radios, detection accuracy, or motors).

## Interactive firmware bridge

```sh
just bridge-build
out/native/firmware_bridge camera   # or: nano
```

Commands (JSON reply per line): `connect`, `disconnect`, `inspect`, `tick MS`, `freeze MS`, `haptic HEX` (camera), `sample HEX` (Nano, 64 zone bytes).

## Physical bench checklist

1. Verify wiring against [HARDWARE.md](../../firmware/HARDWARE.md), flash both boards (`just boards`, `just ports`, `just flash-nano`, `just flash-camera`, `just phone`), and pair in Settings.
2. Confirm live ToF, IMU, and camera updates; verify left/center/right motors via pad test.
3. Test targets left, center, right, and emergency range; kill the phone mid-alert and confirm the pad stops when the lease expires.
4. Power-cycle each board alone: camera-only keeps vision + pad + SOS; Nano-only keeps voice + phone vibration and reports pad off. Both reconnect without restarting the app.
5. Block ToF, cover camera, and drop radio; each must announce loss, never clear.

`tests/artifacts/` is git-ignored and may contain credentials; copy reviewed outputs elsewhere rather than un-ignoring it.
