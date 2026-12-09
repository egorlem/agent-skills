#!/usr/bin/env python3
"""Конверсия цветов для Philips Hue: RGB/HSV → xy, xy → RGB, клампинг в gamut.

Формулы — из официальной документации Hue («Color Conversion Formulas»):
gamma-коррекция sRGB → XYZ (Wide RGB D65) → xy; обратно через те же матрицы.

Примеры:
    python3 scripts/color.py rgb 255 0 100
    python3 scripts/color.py rgb 0.2 0.4 0.9 --gamut C
    python3 scripts/color.py xy 0.675 0.322
    python3 scripts/color.py hsv 300 80 90
    python3 scripts/color.py gamut C          # углы треугольника

Замечание: Hue API v2 отдаёт gamut каждой лампы в `color.gamut` — на практике лучше
брать его, а не хардкодить; таблицы ниже — для v1 и для проверок.
"""
from __future__ import annotations

import argparse
import json
import math
import sys

# Углы треугольника gamut из официальной документации.
GAMUTS: dict[str, tuple[tuple[float, float], ...]] = {
    "C": ((0.6915, 0.3038), (0.17, 0.7), (0.1532, 0.0475)),   # новые модели
    "B": ((0.675, 0.322), (0.409, 0.518), (0.167, 0.04)),     # старые Hue-лампы
    "A": ((0.704, 0.296), (0.2151, 0.7106), (0.138, 0.08)),   # LivingColors и др.
    "default": ((1.0, 0.0), (0.0, 1.0), (0.0, 0.0)),
}


def gamma_correct(value: float) -> float:
    return ((value + 0.055) / 1.055) ** 2.4 if value > 0.04045 else value / 12.92


def gamma_inverse(value: float) -> float:
    return 1.055 * (value ** (1.0 / 2.4)) - 0.055 if value > 0.0031308 else 12.92 * value


def rgb_to_xy(red: float, green: float, blue: float) -> tuple[float, float, float]:
    """RGB (0..1) → (x, y, brightness). brightness = Y из XYZ."""
    r = gamma_correct(red)
    g = gamma_correct(green)
    b = gamma_correct(blue)

    xyz_x = r * 0.4124 + g * 0.3576 + b * 0.1805
    xyz_y = r * 0.2126 + g * 0.7152 + b * 0.0722
    xyz_z = r * 0.0193 + g * 0.1192 + b * 0.9505

    total = xyz_x + xyz_y + xyz_z
    if total <= 0.0:
        return 0.0, 0.0, 0.0
    return xyz_x / total, xyz_y / total, xyz_y


def xy_to_rgb(x: float, y: float, brightness: float = 1.0) -> tuple[float, float, float]:
    """xy + яркость → RGB (0..1, может выходить за диапазон — нормализуется вызывающим)."""
    if y <= 0.0:
        return 0.0, 0.0, 0.0
    z = 1.0 - x - y
    xyz_y = brightness
    xyz_x = (xyz_y / y) * x
    xyz_z = (xyz_y / y) * z

    r = xyz_x * 1.656492 - xyz_y * 0.354851 - xyz_z * 0.255038
    g = -xyz_x * 0.707196 + xyz_y * 1.655397 + xyz_z * 0.036152
    b = xyz_x * 0.051713 - xyz_y * 0.121364 + xyz_z * 1.011530

    r = max(0.0, gamma_inverse(r))
    g = max(0.0, gamma_inverse(g))
    b = max(0.0, gamma_inverse(b))

    peak = max(r, g, b)
    if peak > 1.0:
        r, g, b = r / peak, g / peak, b / peak
    return r, g, b


def hsv_to_rgb(hue: float, saturation: float, value: float) -> tuple[float, float, float]:
    """Hue 0..360, saturation/value 0..1."""
    chroma = saturation * value
    sector = (hue / 60.0) % 6.0
    second = chroma * (1.0 - abs(sector % 2.0 - 1.0))
    offset = value - chroma

    if sector < 1:
        r, g, b = chroma, second, 0.0
    elif sector < 2:
        r, g, b = second, chroma, 0.0
    elif sector < 3:
        r, g, b = 0.0, chroma, second
    elif sector < 4:
        r, g, b = 0.0, second, chroma
    elif sector < 5:
        r, g, b = second, 0.0, chroma
    else:
        r, g, b = chroma, 0.0, second
    return r + offset, g + offset, b + offset


def _cross(ax: float, ay: float, bx: float, by: float) -> float:
    return ax * by - ay * bx


def in_gamut(x: float, y: float, gamut: str = "C") -> bool:
    (rx, ry), (gx, gy), (bx, by) = GAMUTS[gamut]
    v1x, v1y = gx - rx, gy - ry
    v2x, v2y = bx - rx, by - ry
    qx, qy = x - rx, y - ry
    denominator = _cross(v1x, v1y, v2x, v2y)
    if denominator == 0.0:
        return False
    s = _cross(qx, qy, v2x, v2y) / denominator
    t = _cross(v1x, v1y, qx, qy) / denominator
    return s >= 0.0 and t >= 0.0 and s + t <= 1.0


def _closest_on_segment(ax: float, ay: float, bx: float, by: float, px: float,
                        py: float) -> tuple[float, float]:
    abx, aby = bx - ax, by - ay
    length_sq = abx * abx + aby * aby
    if length_sq == 0.0:
        return ax, ay
    t = ((px - ax) * abx + (py - ay) * aby) / length_sq
    t = max(0.0, min(1.0, t))
    return ax + abx * t, ay + aby * t


def clamp_to_gamut(x: float, y: float, gamut: str = "C") -> tuple[float, float]:
    """Ближайшая точка внутри треугольника gamut (как в официальном примере)."""
    if in_gamut(x, y, gamut):
        return x, y

    (rx, ry), (gx, gy), (bx, by) = GAMUTS[gamut]
    candidates = [
        _closest_on_segment(rx, ry, gx, gy, x, y),
        _closest_on_segment(bx, by, rx, ry, x, y),
        _closest_on_segment(gx, gy, bx, by, x, y),
    ]
    return min(candidates, key=lambda point: math.hypot(point[0] - x, point[1] - y))


def main() -> int:
    parser = argparse.ArgumentParser(description="Hue color conversion")
    parser.add_argument("mode", choices=["rgb", "xy", "hsv", "gamut"])
    parser.add_argument("values", nargs="*", type=float)
    parser.add_argument("--gamut", default="C", choices=sorted(GAMUTS))
    parser.add_argument("--json", action="store_true", help="машиночитаемый вывод")
    args = parser.parse_args()

    if args.mode == "gamut":
        for label, point in zip(("red", "green", "blue"), GAMUTS[args.gamut]):
            print(f"{label:5s} {point[0]:.4f} {point[1]:.4f}")
        return 0

    expected = 2 if args.mode == "xy" else 3
    if len(args.values) not in (expected, expected + 1):
        print(f"для режима {args.mode} нужно {expected} значения (и опционально яркость)",
              file=sys.stderr)
        return 2

    first = args.values[0]
    second = args.values[1]
    third = args.values[2] if len(args.values) > 2 else None

    if args.mode == "rgb":
        if max(first, second, third) > 1.0:
            red, green, blue = (value / 255.0 for value in (first, second, third))
        else:
            red, green, blue = first, second, third
        x, y, brightness = rgb_to_xy(red, green, blue)
    elif args.mode == "hsv":
        x, y, brightness = rgb_to_xy(*hsv_to_rgb(first, second / 100.0, third / 100.0))
    else:
        x, y = first, second
        brightness = third if third is not None else 1.0

    clamped = clamp_to_gamut(x, y, args.gamut)
    inside = in_gamut(x, y, args.gamut)

    if args.json:
        payload = {
            "xy": {"x": round(clamped[0], 4), "y": round(clamped[1], 4)},
            "brightness": round(brightness, 4),
            "clamped": not inside,
        }
        print(json.dumps(payload))
        return 0
    print(f"xy         {x:.4f} {y:.4f}   (gamut {args.gamut}: {'inside' if inside else 'outside'})")
    if clamped != (x, y):
        print(f"clamped    {clamped[0]:.4f} {clamped[1]:.4f}")
    red, green, blue = xy_to_rgb(*clamped, brightness)
    print(f"rgb        {red:.3f} {green:.3f} {blue:.3f}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
