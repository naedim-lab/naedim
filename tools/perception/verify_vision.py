#!/usr/bin/env python3

import hashlib
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def inspect_model(data):
    # Read the few public TFLite FlatBuffer fields needed here. Dynamic output
    # shapes are checked by D0Contract after native allocation.
    def u32(p):
        return struct.unpack_from("<I", data, p)[0]

    def field(table, i):
        vt = table - struct.unpack_from("<i", data, table)[0]
        size = struct.unpack_from("<H", data, vt)[0]
        offset = struct.unpack_from("<H", data, vt + 4 + i * 2)[0] if 4 + i * 2 < size else 0
        return table + offset if offset else None

    def ref(p):
        return p + u32(p)

    def vector(table, i):
        p = field(table, i)
        if p is None:
            return []
        p = ref(p)
        return [p + 4 + j * 4 for j in range(u32(p))]

    def string(p):
        p = ref(p)
        return data[p + 4 : p + 4 + u32(p)].decode()

    if data[4:8] != b"TFL3":
        raise ValueError("Not a TFLite FlatBuffer")
    model = u32(0)
    graph = ref(vector(model, 2)[0])
    tensors = [ref(p) for p in vector(graph, 0)]
    codes = [ref(p) for p in vector(model, 1)]
    inputs = []
    for p in vector(graph, 1):
        tensor = tensors[u32(p)]
        typ = field(tensor, 1)
        inputs.append(
            {
                "name": string(field(tensor, 3)),
                "shape": [u32(q) for q in vector(tensor, 0)],
                "type": data[typ] if typ else 0,
            }
        )
    outputs = [string(field(tensors[u32(p)], 3)) for p in vector(graph, 2)]
    postprocess = []
    for p in vector(graph, 3):
        op = ref(p)
        index = field(op, 0)
        code = codes[u32(index) if index else 0]
        custom = field(code, 1)
        if custom and string(custom) == "TFLite_Detection_PostProcess":
            postprocess.append([string(field(tensors[u32(q)], 3)) for q in vector(op, 2)])
    # Buffers stored after the FlatBuffer (offset > 1) load empty in the app's
    # LiteRT 1.4 runtime: "Input tensor N lacks data".
    external = 0
    for p in vector(model, 4):
        offset = field(ref(p), 1)
        if offset and struct.unpack_from("<Q", data, offset)[0] > 1:
            external += 1
    return {"inputs": inputs, "outputs": outputs, "postprocess": postprocess, "external_buffers": external}


MODELS = [
    ("vision_sidewalk_manifest.json", "sidewalk_metadata.json", 29),
    ("vision_indoor_manifest.json", "indoor_metadata.json", 15),
]


def verify_d0(assets, manifest_name, metadata_name, classes):
    manifest = json.loads((assets / manifest_name).read_text())
    for filename, expected in manifest["sha256"].items():
        if hashlib.sha256((assets / filename).read_bytes()).hexdigest() != expected:
            raise ValueError(f"{filename}: checksum mismatch; review and benchmark the replacement")
    meta = json.loads((assets / metadata_name).read_text())
    if meta["num_classes"] != classes or len(meta["class_names"]) != classes:
        raise ValueError(f"{metadata_name}: expected {classes} classes")
    report = {}
    for model in manifest["sha256"]:
        if not model.endswith(".tflite"):
            continue
        data = (assets / model).read_bytes()
        spec = inspect_model(data)
        shapes = [[1, 512, 512, 3], [1, 3, 512, 512]]
        inputs = spec["inputs"]
        if (
            len(inputs) != 1
            or inputs[0]["type"] != 0
            or inputs[0]["shape"] not in shapes
            or len(spec["outputs"]) != 1
            or spec["postprocess"]
            or spec["external_buffers"]
        ):
            raise ValueError(f"{model} does not match the raw float32 D0 adapter")
        report[model] = {"bytes": len(data), "tensors": spec}
    return report


def main():
    assets = ROOT / "apps/companion/assets/models"
    bundled = {p.name for p in assets.glob("*.tflite")}
    report = {}
    for manifest_name, metadata_name, classes in MODELS:
        report.update(verify_d0(assets, manifest_name, metadata_name, classes))
    if bundled != set(report):
        raise ValueError(f"models without a manifest: {sorted(bundled - set(report))}")
    print(
        json.dumps(
            {
                "result": "pass",
                "models": report,
                "native_inference": "not run; use Android detector-check.jpg benchmark",
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
