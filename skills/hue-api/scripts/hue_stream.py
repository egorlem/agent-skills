#!/usr/bin/env python3
"""Генератор кадров HueStream v2 (stdout) для Entertainment streaming.

Формат кадра (проверено на бридже BSB002, прошивка 1.78):

    0..8    b"HueStream"      магия: без неё бридж молча дропает кадры
    9       api = 2
    10      reserved
    11      sequence (0..255)
    12..13  reserved
    14      colorspace: 0 = RGB, 1 = XYB
    15      reserved
    16..51  area id (36 байт ascii)
    далее по 7 байт на канал: channel_id, a, b, c (uint16 big-endian)

Использование:

    python3 hue_stream.py --area <id> --seconds 5 --fps 25 --hue 0.55 \\
      | openssl s_client -dtls1_2 -connect <bridge>:2100 \\
          -psk "$HUE_CLIENTKEY" -psk_identity "$HUE_KEY" \\
          -cipher PSK-AES128-GCM-SHA256 -quiet

Перед запуском зону надо открыть: PUT entertainment_configuration/<area>
{"action":"start"}, после — {"action":"stop"}. Без активности 10 секунд бридж
закрывает сессию сам.

Best practice: отправлять 50–60 кадров/с (можно повторять значения), но менять
состояние не чаще ~12.5 Гц — поэтому здесь есть отдельный `--change-hz`.
"""

from __future__ import annotations

import argparse
import colorsys
import math
import struct
import sys
import time

MAGIC = b"HueStream"
HEADER_LEN = 52
CHANNEL_LEN = 7
COLORSPACE_RGB = 0
COLORSPACE_XYB = 1


def build_frame(area: str, sequence: int, colorspace: int, channels: list[tuple[int, int, int, int]]) -> bytes:
    area_bytes = area.encode()
    if len(area_bytes) != 36:
        raise ValueError(f"area id must be 36 characters, got {len(area_bytes)}")
    header = MAGIC + bytes([2, 0, sequence & 0xFF, 0, 0, colorspace, 0]) + area_bytes
    body = b"".join(bytes([ch & 0xFF]) + struct.pack(">HHH", a, b, c) for ch, a, b, c in channels)
    frame = header + body
    assert len(frame) == HEADER_LEN + CHANNEL_LEN * len(channels), len(frame)
    return frame


def main() -> int:
    parser = argparse.ArgumentParser(description="HueStream v2 frame generator")
    parser.add_argument("--area", required=True, help="entertainment_configuration id (36 chars)")
    parser.add_argument("--seconds", type=float, default=5.0)
    parser.add_argument("--fps", type=float, default=50.0)
    parser.add_argument("--change-hz", type=float, default=12.0,
                        help="частота изменения значений (best practice: <12.5 Гц)")
    parser.add_argument("--channel", type=int, action="append", default=None,
                        help="channel id, repeatable (default: 0 and 1)")
    parser.add_argument("--hue", type=float, default=0.55, help="start hue 0..1")
    parser.add_argument("--hue-step", type=float, default=0.004, help="hue shift per frame")
    parser.add_argument("--pulse", action="store_true", help="pulse brightness")
    args = parser.parse_args()

    channels = args.channel or [0, 1]
    interval = 1.0 / args.fps
    frames = max(1, int(args.seconds * args.fps))
    # Отправляем часто, но меняем значения редко: ZigBee отдаёт максимум 25 сообщений/с.
    change_every = max(1, int(round(args.fps / max(0.1, args.change_hz))))

    out = sys.stdout.buffer
    start = time.monotonic()
    for index in range(frames):
        step = index // change_every
        level = 0.5 + 0.5 * math.sin(step * 0.08) if args.pulse else 1.0
        payload = []
        for channel_index, channel in enumerate(channels):
            hue = (args.hue + args.hue_step * step + channel_index * 0.05) % 1.0
            red, green, blue = colorsys.hsv_to_rgb(hue, 0.85, level)
            payload.append((channel, int(red * 65535), int(green * 65535), int(blue * 65535)))
        out.write(build_frame(args.area, index, COLORSPACE_RGB, payload))
        out.flush()

        deadline = start + (index + 1) * interval
        delay = deadline - time.monotonic()
        if delay > 0:
            time.sleep(delay)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
