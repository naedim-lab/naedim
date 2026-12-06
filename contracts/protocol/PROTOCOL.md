# Wire protocol

Protocol version 3, byte 0 of every status packet (mismatched units are rejected). Little endian; verified against `wire_fixtures.json`.

## Sensor BLE (`Naedim-Sensor` / `Naedim-Sensor-SIM`)

UUID base: `c0de000N-7e57-4c4e-8a5e-5ca4e0000000` (all packets ≤ 20 bytes; `5, 7, 8` retired). App reads/subscribes to Status first and waits for version 3 within 3 s.

| N | Characteristic | Properties | Payload |
| --- | --- | --- | --- |
| 1 | Service | | |
| 2 | ToF | read, notify | 20 bytes × 4 packets/frame (`firstRow` 0, 2, 4, 6) |
| 3 | IMU | read, notify | 16 bytes, up to 25 Hz |
| 4 | Status | read, notify | 12 bytes, 1 Hz |
| 6 | Diagnostics | read, notify | 20 bytes, 1 Hz |

- **ToF:** `[seq, 0x77, firstRow, ageMs, 16 zones]`. Units: `1–254` × 20 mm; `0` no target, `255` invalid (both mean unknown, never clear; ST status 5 only). Drops frames > 255 ms old.
- **IMU:** `seq (u8)`, `flags (u8, bit0=magCal)`, `pitch/roll (i16, 0.01°)`, `heading (u16, 0.01°)`, `ax/ay/az (i16 mg; x right, y forward, z up)`, `gyro (u16, 0.1°/s)`.
- **Diagnostics:** `[fmt=1, sim, flags (bit0=bleUp), tofBlind, u32 tofErr, u32 imuRej, u32 cmdRej, u32 dropped]`.

### Status

| Byte | Field |
| --- | --- |
| 0 | Protocol version, 3 |
| 1 | Battery 0–100, or 255 unknown |
| 2 | Flags: `bit0` charging, `bit1` fresh sensor, `bit2` fresh IMU, `bit3` driver ok, `bit4` live phone cmd, `bit5` supervisor fitted |
| 3–5 | Firmware `major, minor, patch` (`0.2.0`) |
| 6 | Frames in last window |
| 7 | Last accepted haptic seq |
| 8–11 | Uptime (`u32` s) |

### Haptic command (camera unit)

`[left, center, right, pattern, ttl10ms, seq]` (all `u8`). Patterns: `0` off, `1` steady, `2` slow pulse, `3` fast pulse, `4` alarm, `5` tick, `6` SOS.

- TTL `10–2550 ms` (`0` only for off); phone sends `600 ms` every `200 ms`. Identical renewals keep pulse phase.
- Sequence must advance by `1–127` (mod 256) during a live lease; one transport owns the lease at a time.
- Every write replies `[seq, accepted]`; phone falls back to its own vibration after `250 ms` or refusal.

## Camera Wi-Fi

WPA2 AP (credentials in `CameraConfig.local.h`, or `naedim://pair?v=1&ssid=NAME&pass=PASS`). WebSocket at `ws://192.168.4.1/ws`.

| Direction | Binary message |
| --- | --- |
| camera → phone | `[0x01, seq u16, ageMs u16, JPEG]` (QVGA, ≤ 128 KiB, ≤ 200 ms old) |
| camera → phone | `[0x02, status (12 B)]` (on open and 1 Hz; must arrive within 3 s) |
| phone → camera | `[0x10, haptic (6 B)]` |
| camera → phone | `[0x11, seq, accepted]` |
| phone → camera | `[0x12, id]` (SVGA 800×600 detail request; 2.5 s cooldown, 1.5 s timeout) |
| camera → phone | `[0x03, id, age u16, w u16, h u16, JPEG]` or `[0x03, id]` on refusal |

Optional HTTP diagnostics on `:8080` (`Authorization: Bearer TOKEN`): `GET /capture`, `GET /status`, `POST /haptic` (6 bytes).

## USB serial (115200 baud)

Frame: `AA 55 type len payload[≤20] crcLo crcHi` (CRC-16/CCITT-FALSE over `type..payload`; 100 ms gap resets parser). Nano ignores RX; ESP32 UART0 takes haptics and sends acks (JPEGs stay on Wi-Fi).

| Type | Payload |
| --- | --- |
| 0x01 | ToF packet, 20 bytes |
| 0x02 | IMU, 16 bytes |
| 0x03 | Status, 12 bytes |
| 0x04 | Diagnostics, 20 bytes |
| 0x10 | Haptic, 6 bytes |
| 0x11 | Ack `[seq, accepted]` |
