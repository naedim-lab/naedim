#!/usr/bin/env python3

from __future__ import annotations

import math
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _arc_path(cx: float, cy: float, r: float, start: float, sweep: float) -> str:
    x1 = cx + r * math.cos(start)
    y1 = cy + r * math.sin(start)
    end = start + sweep
    x2 = cx + r * math.cos(end)
    y2 = cy + r * math.sin(end)
    large = 1 if abs(sweep) > math.pi else 0
    return f"M {x1:.3f} {y1:.3f} A {r:.3f} {r:.3f} 0 {large} 1 {x2:.3f} {y2:.3f}"


def build_svg(*, mark_scale: float = 0.60, rounded: bool = False) -> str:
    """Build a 1024x1024 SVG matching `_NaedimMarkPainter`."""
    size = 1024.0
    m = size * mark_scale
    ox = (size - m) / 2.0 - m * 0.015
    oy = (size - m) / 2.0 - m * 0.012

    def pt(u: float, v: float) -> str:
        return f"{ox + u * m:.3f} {oy + v * m:.3f}"

    cane = f"M {pt(0.14, 0.84)} C {pt(0.22, 0.54)}, {pt(0.36, 0.34)}, {pt(0.55, 0.21)}"

    arc_cx = ox + 0.39 * m
    arc_cy = oy + 0.56 * m
    inner_wave = _arc_path(arc_cx, arc_cy, 0.31 * m, -math.pi * 0.16, math.pi * 0.39)
    outer_wave = _arc_path(arc_cx, arc_cy, 0.49 * m, -math.pi * 0.21, math.pi * 0.48)

    clip_open = '<clipPath id="r"><rect width="1024" height="1024" rx="224" ry="224"/></clipPath>' if rounded else ""
    group_attr = ' clip-path="url(#r)"' if rounded else ""

    return f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="bg" x1="12%" y1="6%" x2="88%" y2="94%">
      <stop offset="0%" stop-color="#4250C7"/>
      <stop offset="52%" stop-color="#293391"/>
      <stop offset="100%" stop-color="#131747"/>
    </linearGradient>
    <radialGradient id="glow" cx="38%" cy="22%" r="64%">
      <stop offset="0%" stop-color="#7B88FF" stop-opacity="0.28"/>
      <stop offset="60%" stop-color="#4B58D1" stop-opacity="0.06"/>
      <stop offset="100%" stop-color="#131747" stop-opacity="0"/>
    </radialGradient>
    {clip_open}
  </defs>
  <g{group_attr}>
    <rect width="1024" height="1024" fill="url(#bg)"/>
    <rect width="1024" height="1024" fill="url(#glow)"/>
    <path d="{outer_wave}" fill="none" stroke="#FFFFFF" stroke-opacity="0.48"
          stroke-width="{0.088 * m:.3f}" stroke-linecap="round"/>
    <path d="{inner_wave}" fill="none" stroke="#FFFFFF" stroke-opacity="0.88"
          stroke-width="{0.098 * m:.3f}" stroke-linecap="round"/>
    <path d="{cane}" fill="none" stroke="#FFFFFF"
          stroke-width="{0.138 * m:.3f}" stroke-linecap="round" stroke-linejoin="round"/>
  </g>
</svg>
"""


def render_png(svg_path: Path, out_path: Path, px: int, *, opaque: bool = True) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        "magick",
        "-background",
        "none",
        str(svg_path),
        "-filter",
        "Lanczos",
        "-resize",
        f"{px}x{px}",
    ]
    if opaque:
        cmd += ["-alpha", "remove", "-alpha", "off"]
    cmd += [f"PNG32:{out_path}" if not opaque else f"PNG24:{out_path}"]
    subprocess.run(cmd, check=True)


def main() -> None:
    ios_dir = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    ios_icons: list[tuple[str, int]] = [
        ("Icon-App-1024x1024@1x.png", 1024),
        ("Icon-App-20x20@1x.png", 20),
        ("Icon-App-20x20@2x.png", 40),
        ("Icon-App-20x20@3x.png", 60),
        ("Icon-App-29x29@1x.png", 29),
        ("Icon-App-29x29@2x.png", 58),
        ("Icon-App-29x29@3x.png", 87),
        ("Icon-App-40x40@1x.png", 40),
        ("Icon-App-40x40@2x.png", 80),
        ("Icon-App-40x40@3x.png", 120),
        ("Icon-App-60x60@2x.png", 120),
        ("Icon-App-60x60@3x.png", 180),
        ("Icon-App-76x76@1x.png", 76),
        ("Icon-App-76x76@2x.png", 152),
        ("Icon-App-83.5x83.5@2x.png", 167),
    ]

    android_dir = ROOT / "android/app/src/main/res"
    android_icons: list[tuple[str, int]] = [
        ("mipmap-mdpi/ic_launcher.png", 48),
        ("mipmap-hdpi/ic_launcher.png", 72),
        ("mipmap-xhdpi/ic_launcher.png", 96),
        ("mipmap-xxhdpi/ic_launcher.png", 144),
        ("mipmap-xxxhdpi/ic_launcher.png", 192),
    ]

    web_dir = ROOT / "web"

    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        standard_svg = tmp_path / "icon_standard.svg"
        maskable_svg = tmp_path / "icon_maskable.svg"
        favicon_svg = tmp_path / "icon_favicon.svg"

        standard_svg.write_text(build_svg(mark_scale=0.62, rounded=False))
        maskable_svg.write_text(build_svg(mark_scale=0.52, rounded=False))
        favicon_svg.write_text(build_svg(mark_scale=0.68, rounded=True))

        for name, px in ios_icons:
            render_png(standard_svg, ios_dir / name, px, opaque=True)

        for rel, px in android_icons:
            render_png(standard_svg, android_dir / rel, px, opaque=True)

        render_png(standard_svg, web_dir / "icons/Icon-192.png", 192, opaque=True)
        render_png(standard_svg, web_dir / "icons/Icon-512.png", 512, opaque=True)
        render_png(maskable_svg, web_dir / "icons/Icon-maskable-192.png", 192, opaque=True)
        render_png(maskable_svg, web_dir / "icons/Icon-maskable-512.png", 512, opaque=True)
        render_png(favicon_svg, web_dir / "favicon.png", 32, opaque=False)

    print("Generated all iOS, Android, and Web app icons.")


if __name__ == "__main__":
    main()
