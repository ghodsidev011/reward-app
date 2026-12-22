#!/usr/bin/env python3
"""تولید لوگوی جایزک بدون وابستگی خارجی (فقط کتابخانه استاندارد پایتون).

خروجی: یک PNG مربعی ۵۱۲×۵۱۲ با گوشه‌های گرد، پس‌زمینه نارنجی، حلقه و تیک سفید
و جرقه طلایی. همین فایل منبع ساخت آیکون‌های اندروید با flutter_launcher_icons است.
"""
import math
import struct
import sys
import zlib
from pathlib import Path

SIZE = 512
SS = 2  # supersampling برای لبه‌های نرم
N = SIZE * SS

BG_TOP = (255, 138, 31)
BG_BOTTOM = (255, 90, 0)
WHITE = (255, 255, 255)
GOLD = (255, 214, 92)
SHADOW = (150, 55, 0)


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else hi if v > hi else v


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def rounded_rect_alpha(x, y):
    """alpha برای مربع گرد با شعاع گوشه ۲۲٪ اندازه."""
    half = SIZE / 2.0
    r = SIZE * 0.22
    dx = abs(x - half)
    dy = abs(y - half)
    # فاصله علامت‌دار از مستطیل گرد (منفی = داخل)
    qx = max(dx - (half - r), 0.0)
    qy = max(dy - (half - r), 0.0)
    dist = math.hypot(qx, qy) - r
    return clamp(0.5 - dist)


def dist_segment(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    t = clamp((wx * vx + wy * vy) / (vx * vx + vy * vy))
    return math.hypot(px - (ax + t * vx), py - (ay + t * vy))


def in_star(px, py, cx, cy, outer, inner):
    """ستاره چهارپر."""
    dx, dy = abs(px - cx), abs(py - cy)
    if dx + dy > outer * 1.35:
        return False
    # معادله ساده ستاره چهارپر: |x|^p + |y|^p <= r^p با p ~ 0.55
    p = 0.58
    return (dx ** p + dy ** p) <= (outer ** p)


def sample(x, y):
    """رنگ و آلفای نقطه (x,y) در فضای ۰..SIZE."""
    cx = cy = SIZE / 2.0
    # پس‌زمینه گرادیانی
    t = clamp((x * 0.35 + y * 0.65) / SIZE)
    bg = mix(BG_TOP, BG_BOTTOM, t)
    # سایه نرم زیر نشان
    d_center = math.hypot(x - cx, y - (cy + 12))
    shadow = clamp((170 - d_center) / 70.0) * 0.22
    col = mix(bg, SHADOW, shadow * (1 - clamp((150 - math.hypot(x - cx, y - cy)) / 18.0)))

    # حلقه سفید
    r = math.hypot(x - cx, y - cy)
    ring = 118 <= r <= 146
    if ring:
        col = WHITE

    # تیک سفید
    w = 19
    d1 = dist_segment(x, y, cx - 64, cy + 2, cx - 18, cy + 48)
    d2 = dist_segment(x, y, cx - 18, cy + 48, cx + 74, cy - 48)
    if min(d1, d2) <= w:
        col = WHITE

    # جرقه طلایی بالا-راست
    if in_star(x, y, cx + 102, cy - 100, 46, 12):
        col = GOLD

    return col, rounded_rect_alpha(x, y)


def render():
    # برای هر پیکسل خروجی، SS×SS نمونه می‌گیریم و میانگین می‌گیریم.
    rows = []
    for py in range(SIZE):
        row = bytearray()
        for px in range(SIZE):
            r = g = b = a = 0.0
            for sy in range(SS):
                for sx in range(SS):
                    x = px + (sx + 0.5) / SS
                    y = py + (sy + 0.5) / SS
                    col, alpha = sample(x, y)
                    r += col[0] * alpha
                    g += col[1] * alpha
                    b += col[2] * alpha
                    a += alpha
            n = SS * SS
            a_out = a / n
            if a_out > 0:
                row += bytes(
                    (
                        int(clamp(r / a, 0.0, 255.0) + 0.5),
                        int(clamp(g / a, 0.0, 255.0) + 0.5),
                        int(clamp(b / a, 0.0, 255.0) + 0.5),
                        int(clamp(a_out) * 255 + 0.5),
                    )
                )
            else:
                row += b"\x00\x00\x00\x00"
        rows.append(bytes(row))
    return rows


def write_png(path, rows):
    raw = b"".join(b"\x00" + row for row in rows)

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    path.write_bytes(png)


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/images/logo.png")
    out.parent.mkdir(parents=True, exist_ok=True)
    write_png(out, render())
    print(f"logo generated: {out} ({out.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
