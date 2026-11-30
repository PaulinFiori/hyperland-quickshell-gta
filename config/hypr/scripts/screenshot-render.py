#!/usr/bin/env python3
import datetime
import json
import math
import os
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFont


def hex_to_rgba(hex_str, alpha=255):
    s = (hex_str or "#FF4D8D").lstrip("#")
    if len(s) == 6:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), alpha)
    return (255, 77, 141, alpha)


def load_font(size):
    candidates = [
        "/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/usr/share/fonts/truetype/ubuntu/Ubuntu-B.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


def draw_arrow(draw, x1, y1, x2, y2, color, width):
    dx = x2 - x1
    dy = y2 - y1
    dist = math.hypot(dx, dy)
    if dist < 2:
        return
    head_len = max(14, width * 4.2)
    angle = math.atan2(dy, dx)
    # Encurta a haste até a base da ponta
    sx2 = x2 - math.cos(angle) * (head_len * 0.65)
    sy2 = y2 - math.sin(angle) * (head_len * 0.65)
    draw.line([(x1, y1), (sx2, sy2)], fill=color, width=width)

    p1 = (x2, y2)
    p2 = (
        x2 - head_len * math.cos(angle - math.pi / 6.5),
        y2 - head_len * math.sin(angle - math.pi / 6.5),
    )
    p3 = (
        x2 - head_len * math.cos(angle + math.pi / 6.5),
        y2 - head_len * math.sin(angle + math.pi / 6.5),
    )
    draw.polygon([p1, p2, p3], fill=color)


def main():
    if len(sys.argv) < 2:
        sys.exit(1)

    payload_path = sys.argv[1]
    with open(payload_path, "r", encoding="utf-8") as f:
        job = json.load(f)

    src_path = job["src"]
    rx = int(round(job["x"]))
    ry = int(round(job["y"]))
    rw = max(1, int(round(job["w"])))
    rh = max(1, int(round(job["h"])))
    annotations = job.get("annotations", [])

    im = Image.open(src_path).convert("RGBA")
    rx = max(0, min(im.width - 1, rx))
    ry = max(0, min(im.height - 1, ry))
    rx2 = max(rx + 1, min(im.width, rx + rw))
    ry2 = max(ry + 1, min(im.height, ry + rh))

    cropped = im.crop((rx, ry, rx2, ry2))

    # 1. Primeiro aplica censura/pixelado real sobre os pixels da imagem
    for ann in annotations:
        if ann.get("tool") == "pixelate":
            ax1 = max(0, min(cropped.width, int(round(min(ann["x1"], ann["x2"]) - rx))))
            ay1 = max(0, min(cropped.height, int(round(min(ann["y1"], ann["y2"]) - ry))))
            ax2 = max(0, min(cropped.width, int(round(max(ann["x1"], ann["x2"]) - rx))))
            ay2 = max(0, min(cropped.height, int(round(max(ann["y1"], ann["y2"]) - ry))))
            if ax2 - ax1 >= 4 and ay2 - ay1 >= 4:
                region = cropped.crop((ax1, ay1, ax2, ay2))
                block = 12
                sw = max(1, (ax2 - ax1) // block)
                sh = max(1, (ay2 - ay1) // block)
                mosaic = region.resize((sw, sh), Image.BILINEAR).resize((ax2 - ax1, ay2 - ay1), Image.NEAREST)
                cropped.paste(mosaic, (ax1, ay1))

    # 2. Camada transparente para marca-texto e desenhos nítidos
    overlay = Image.new("RGBA", cropped.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)

    for ann in annotations:
        tool = ann.get("tool")
        w = max(2, int(round(ann.get("width", 4))))
        col = hex_to_rgba(ann.get("color", "#FF4D8D"), 255)

        if tool == "arrow":
            draw_arrow(
                draw,
                ann["x1"] - rx, ann["y1"] - ry,
                ann["x2"] - rx, ann["y2"] - ry,
                col, w,
            )
        elif tool == "rect":
            x1 = min(ann["x1"], ann["x2"]) - rx
            y1 = min(ann["y1"], ann["y2"]) - ry
            x2 = max(ann["x1"], ann["x2"]) - rx
            y2 = max(ann["y1"], ann["y2"]) - ry
            draw.rounded_rectangle([x1, y1, x2, y2], radius=6, outline=col, width=w)
        elif tool in ("pen", "highlight"):
            pts = ann.get("points", [])
            if len(pts) >= 2:
                mapped = [(p["x"] - rx, p["y"] - ry) for p in pts]
                if tool == "highlight":
                    hl_col = hex_to_rgba(ann.get("color", "#FFD166"), 105)
                    draw.line(mapped, fill=hl_col, width=w * 4, joint="curve")
                else:
                    draw.line(mapped, fill=col, width=w, joint="curve")
        elif tool == "step":
            cx = ann["x1"] - rx
            cy = ann["y1"] - ry
            rad = 15
            draw.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=col, outline=(14, 10, 24, 255), width=2)
            font = load_font(16)
            num_txt = str(ann.get("num", 1))
            bbox = draw.textbbox((0, 0), num_txt, font=font)
            tw = bbox[2] - bbox[0]
            th = bbox[3] - bbox[1]
            draw.text((cx - tw / 2, cy - th / 2 - 2), num_txt, fill=(14, 10, 24, 255), font=font)
        elif tool == "text":
            tx = ann["x1"] - rx
            ty = ann["y1"] - ry
            txt = ann.get("text", "")
            if txt:
                font = load_font(max(16, w * 4 + 6))
                draw.text((tx + 2, ty + 2), txt, fill=(0, 0, 0, 200), font=font)
                draw.text((tx, ty), txt, fill=col, font=font)

    final_img = Image.alpha_composite(cropped, overlay).convert("RGB")

    out_dir = os.path.expanduser("~/Pictures/Screenshots")
    os.makedirs(out_dir, exist_ok=True)
    ts = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    out_path = os.path.join(out_dir, f"Screenshot_{ts}.png")
    final_img.save(out_path, "PNG")

    with open(out_path, "rb") as f:
        subprocess.run(["wl-copy", "--type", "image/png"], input=f.read(), check=False)

    subprocess.run([
        "notify-send",
        "-a", "Screenshot",
        "-i", out_path,
        "✂️ Captura Salva e Copiada",
        f"{final_img.width}×{final_img.height} • ~/Pictures/Screenshots/Screenshot_{ts}.png",
    ], check=False)

    try:
        os.remove(payload_path)
    except Exception:
        pass


if __name__ == "__main__":
    main()
