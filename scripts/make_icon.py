#!/usr/bin/env python3
"""生成「一扫即搜」图标：深蓝底 + 相机取景框 + 放大镜，克制配色。
输出 Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png
同时写一份 base64 文本 Resources/AppIcon.png.b64（workflow 里还原，照 Iris 模式，
避免二进制文件在仓库同步时出问题）。
"""
import base64
import math
import os

from PIL import Image, ImageDraw, ImageFilter

S = 1024
img = Image.new("RGB", (S, S))
px = img.load()
for y in range(S):
    for x in range(0, S, 4):
        t = (x + y) / (2 * S)
        r = int(16 + 26 * t)
        g = int(42 + 52 * (1 - t))
        b = int(96 + 70 * t)
        for dx in range(4):
            px[x + dx, y] = (r, g, b)

# 柔光
glow = Image.new("RGB", (S, S), (0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse([-240, -300, 560, 460], fill=(0, 110, 190))
gd.ellipse([520, 560, 1280, 1280], fill=(30, 60, 200))
img = Image.blend(img, glow.filter(ImageFilter.GaussianBlur(170)), 0.5)

d = ImageDraw.Draw(img, "RGBA")

# 相机取景框四角（用矩形拼 L 形，四边严格对齐）
m, L, w = 176, 176, 42
white = (255, 255, 255, 255)
# 左上 / 右上 / 左下 / 右下：横条 + 竖条
for x0, y0, sx, sy in [(m, m, 1, 1), (S - m, m, -1, 1),
                       (m, S - m, 1, -1), (S - m, S - m, -1, -1)]:
    hx_lo, hx_hi = sorted([x0, x0 + sx * L])
    hy_lo, hy_hi = sorted([y0, y0 + sy * w])
    d.rectangle([hx_lo, hy_lo, hx_hi, hy_hi], fill=white)
    vx_lo, vx_hi = sorted([x0, x0 + sx * w])
    vy_lo, vy_hi = sorted([y0, y0 + sy * L])
    d.rectangle([vx_lo, vy_lo, vx_hi, vy_hi], fill=white)

# 放大镜：圆环 + 手柄（手柄末端与右下取景框保持距离）
cx, cy, r = 452, 442, 182
d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(255, 255, 255, 250), width=52)
hx0 = cx + r * math.cos(math.radians(45))
hy0 = cy + r * math.sin(math.radians(45))
hx1, hy1 = hx0 + 148, hy0 + 148
d.line([(hx0, hy0), (hx1, hy1)], fill=(255, 255, 255, 250), width=62)
d.ellipse([hx1 - 31, hy1 - 31, hx1 + 31, hy1 + 31], fill=(255, 255, 255, 250))

# 镜片高光弧
d.arc([cx - r + 58, cy - r + 58, cx + r - 58, cy + r - 58],
      start=115, end=205, fill=(160, 210, 255, 200), width=30)

root = os.path.join(os.path.dirname(__file__), "..")
icon_dir = os.path.join(root, "Resources/Assets.xcassets/AppIcon.appiconset")
os.makedirs(icon_dir, exist_ok=True)
out = os.path.join(icon_dir, "icon-1024.png")
img.save(out)
with open(out, "rb") as f:
    b64 = base64.b64encode(f.read()).decode()
with open(os.path.join(root, "Resources/AppIcon.png.b64"), "w") as f:
    f.write(b64)
print("wrote", out, os.path.getsize(out), "bytes; b64", len(b64), "chars")
