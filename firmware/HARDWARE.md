# Hardware

## Wiring

- **Nano 33 BLE:** I²C ToF (`VL53L5CX` or `VL53L0X`) on `A4` (SDA) / `A5` (SCL). No motors on the Nano.
- **ESP32-CAM (AI-Thinker, PSRAM required):** Standard camera pins; SD disabled.
  - Motors: `GPIO13` (left), `GPIO14` (center), `GPIO15` (right), driven at 3.3 V through MOSFETs with a gate resistor, pulldown (off during boot), and flyback diode.
  - Decouple motor power from camera/radio. `GPIO15` is a strapping pin (verify cold boot and reset). Remove the `GPIO0` strap after flashing.
  - Optional battery divider must stay under 3.3 V at the ADC.

## Mounting & architecture

- Tip-mounted `VL53L0X` sits ~5 cm up, tilted slightly upward (low obstacles within ~1 m; cane tip handles drop-offs). Align the Nano IMU with it and set `kBodyAxes` in `CaneConfig.h` (x right, y optical forward, z up).
- `CaneGeometry.caneTip` is provisional; override with measured values. Keep magnetometer calibration off until hard-iron offsets are measured with motors off and running.
- Only the camera unit drives the haptic pad, and only while receiving live phone commands (no autonomous reflex).

## Bring-up checks

1. Verify drivers, flyback diodes, and pulldowns before attaching motors; motors must stay off across boot, reset, and flashing.
2. Flash camera and test left, center, right, and all-three motors from the app.
3. Flash Nano; verify pitch/roll axis signs and ToF zone orientation.
4. Confirm glass, dark surfaces, sunlight, and blocked sensors report unknown, never clear.
5. Freeze/disconnect the phone mid-warning (pad must stop when the lease expires), and power-cycle each board individually to confirm fail-loud degradation and clean reconnect.
