# Perception tools

Record Nano IMU sessions, replay sweep rules, and verify bundled vision models.

## Record & replay (USB)

```sh
python3 -m venv .venv && .venv/bin/pip install pyserial==3.5
.venv/bin/python capture.py --port /dev/cu.usbmodemXXXX --participant p01 \
  --session p01-sweeping-01 --label sweeping --seconds 60 --out data/p01-sweeping-01.csv
python3 merge_sessions.py data/p01-*.csv --data-kind real --out data/sessions.csv
python3 sweep.py data/sessions.csv --out data/sweep.json
```

Labels: `sweeping`, `wide_sweeping`, `stationary`, `handling` (record `sweeping` before `wide_sweeping`). Pass `--allow-simulation` for simulated firmware, or `--set wide_ratio=1.4` to tune thresholds.

## Pull Android debug telemetry

Debug builds record real-cane BLE sessions (reset on launch):

```sh
adb exec-out run-as dev.naedim.naedim cat files/sweep-imu-live.csv > data/live.csv
adb exec-out run-as dev.naedim.naedim cat files/workflow-telemetry.jsonl > data/live.jsonl
awk -F, -v OFS=, 'NR==1 || ($3>=10000 && $3<40000) {if (NR>1) $13="sweeping"; print}' \
  data/live.csv > data/live-sweeping.csv
```

## Vision check

`python3 verify_vision.py` checks model/metadata SHA-256 hashes and tensor shapes.
