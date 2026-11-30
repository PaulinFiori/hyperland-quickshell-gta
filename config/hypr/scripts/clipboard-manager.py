#!/usr/bin/env python3
import hashlib
import json
import os
import struct
import subprocess
import sys

PIN_DIR = os.path.expanduser("~/.local/share/quickshell")
PIN_FILE = os.path.join(PIN_DIR, "pinned_clipboard.json")
PIN_IMG_DIR = os.path.join(PIN_DIR, "pinned_images")
THUMB_DIR = "/tmp/qs-clip-thumbs"

os.makedirs(PIN_DIR, exist_ok=True)
os.makedirs(PIN_IMG_DIR, exist_ok=True)
os.makedirs(THUMB_DIR, exist_ok=True)


def get_image_dims(path):
    try:
        from PIL import Image
        with Image.open(path) as im:
            return f"{im.width}×{im.height}"
    except Exception:
        pass
    try:
        with open(path, "rb") as f:
            head = f.read(32)
            if head[:8] == b"\x89PNG\r\n\x1a\n" and len(head) >= 24:
                w, h = struct.unpack(">II", head[16:24])
                return f"{w}×{h}"
    except Exception:
        pass
    return ""


def load_pins():
    if not os.path.exists(PIN_FILE):
        return []
    try:
        with open(PIN_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
            if isinstance(data, list):
                return data
    except Exception:
        pass
    return []


def save_pins(pins):
    tmp = PIN_FILE + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(pins, f, ensure_ascii=False, indent=2)
    os.replace(tmp, PIN_FILE)


def decode_cliphist_bytes(raw_line):
    return subprocess.check_output(
        ["cliphist", "decode"],
        input=(raw_line + "\n").encode("utf-8", errors="surrogateescape"),
        stderr=subprocess.DEVNULL,
    )


def list_items():
    pins = load_pins()
    result = []
    pinned_hashes = set()

    for p in pins:
        is_img = bool(p.get("isImage"))
        img_path = p.get("imgPath", "")
        if is_img and (not img_path or not os.path.exists(img_path)):
            continue
        h = p.get("hash", "")
        if h:
            pinned_hashes.add(h)
        result.append({
            "uid": p.get("uid", f"pin:{h}"),
            "clipId": "",
            "raw": "",
            "preview": p.get("preview", "Imagem fixada" if is_img else ""),
            "isImage": is_img,
            "thumb": ("file://" + img_path) if (is_img and img_path) else "",
            "imgPath": img_path,
            "dims": p.get("dims", get_image_dims(img_path) if is_img else ""),
            "pinned": True,
        })

    try:
        out = subprocess.check_output(
            ["cliphist", "list"], stderr=subprocess.DEVNULL
        ).decode("utf-8", errors="replace")
        for line in out.splitlines()[:55]:
            if "\t" not in line:
                continue
            cid, rest = line.split("\t", 1)
            is_img = rest.startswith("[[ binary data") and any(
                x in rest.lower() for x in ("png", "jpg", "jpeg", "webp", "bmp", "gif")
            )
            thumb = ""
            img_path = ""
            dims = ""
            if is_img:
                tpath = os.path.join(THUMB_DIR, f"{cid}.png")
                if not os.path.exists(tpath):
                    try:
                        raw_bytes = decode_cliphist_bytes(line)
                        with open(tpath, "wb") as f:
                            f.write(raw_bytes)
                    except Exception:
                        tpath = ""
                if tpath and os.path.exists(tpath):
                    img_path = tpath
                    thumb = "file://" + tpath
                    dims = get_image_dims(tpath)
            result.append({
                "uid": f"clip:{cid}",
                "clipId": cid,
                "raw": line,
                "preview": "Imagem copiada" if is_img else rest.strip(),
                "isImage": is_img,
                "thumb": thumb,
                "imgPath": img_path,
                "dims": dims,
                "pinned": False,
            })
    except Exception:
        pass

    return result


def cmd_decode(uid, raw_line):
    if uid.startswith("pin:"):
        pins = load_pins()
        for p in pins:
            if p.get("uid") == uid:
                if p.get("isImage"):
                    ip = p.get("imgPath", "")
                    return {
                        "uid": uid,
                        "isImage": True,
                        "imgUrl": ("file://" + ip) if ip else "",
                        "dims": p.get("dims") or get_image_dims(ip),
                        "fullText": "",
                        "chars": 0,
                        "lines": 0,
                    }
                txt = p.get("text", "")
                return {
                    "uid": uid,
                    "isImage": False,
                    "imgUrl": "",
                    "dims": "",
                    "fullText": txt,
                    "chars": len(txt),
                    "lines": txt.count("\n") + (1 if txt else 0),
                }
        return {"uid": uid, "isImage": False, "fullText": "", "chars": 0, "lines": 0}

    # cliphist item
    cid = uid.split(":", 1)[1] if ":" in uid else ""
    tpath = os.path.join(THUMB_DIR, f"{cid}.png")
    if os.path.exists(tpath) and raw_line.split("\t", 1)[-1].startswith("[[ binary data"):
        return {
            "uid": uid,
            "isImage": True,
            "imgUrl": "file://" + tpath,
            "dims": get_image_dims(tpath),
            "fullText": "",
            "chars": 0,
            "lines": 0,
        }
    try:
        data = decode_cliphist_bytes(raw_line)
        txt = data.decode("utf-8", errors="replace")
        return {
            "uid": uid,
            "isImage": False,
            "imgUrl": "",
            "dims": "",
            "fullText": txt,
            "chars": len(txt),
            "lines": txt.count("\n") + (1 if txt else 0),
        }
    except Exception:
        return {"uid": uid, "isImage": False, "fullText": raw_line, "chars": len(raw_line), "lines": 1}


def cmd_copy(uid, raw_line):
    if uid.startswith("pin:"):
        pins = load_pins()
        for p in pins:
            if p.get("uid") == uid:
                if p.get("isImage"):
                    ip = p.get("imgPath", "")
                    if ip and os.path.exists(ip):
                        with open(ip, "rb") as f:
                            subprocess.run(["wl-copy", "--type", "image/png"], input=f.read(), check=False)
                else:
                    txt = p.get("text", "")
                    subprocess.run(["wl-copy"], input=txt.encode("utf-8"), check=False)
                return
    else:
        try:
            data = decode_cliphist_bytes(raw_line)
            subprocess.run(["wl-copy"], input=data, check=False)
        except Exception:
            pass


def cmd_pin(uid, raw_line, is_image_str):
    pins = load_pins()
    if uid.startswith("pin:"):
        # Desafixar
        new_pins = []
        for p in pins:
            if p.get("uid") == uid:
                ip = p.get("imgPath", "")
                if ip and ip.startswith(PIN_IMG_DIR) and os.path.exists(ip):
                    try:
                        os.remove(ip)
                    except Exception:
                        pass
                continue
            new_pins.append(p)
        save_pins(new_pins)
        return list_items()

    # Fixar item do cliphist
    try:
        raw_bytes = decode_cliphist_bytes(raw_line)
    except Exception:
        return list_items()

    h = hashlib.sha256(raw_bytes).hexdigest()[:16]
    pin_uid = f"pin:{h}"
    if any(p.get("uid") == pin_uid for p in pins):
        return list_items()

    is_img = (is_image_str.lower() == "true")
    if is_img:
        dest = os.path.join(PIN_IMG_DIR, f"{h}.png")
        with open(dest, "wb") as f:
            f.write(raw_bytes)
        dims = get_image_dims(dest)
        pins.insert(0, {
            "uid": pin_uid,
            "hash": h,
            "isImage": True,
            "imgPath": dest,
            "dims": dims,
            "preview": f"Imagem ({dims})" if dims else "Imagem fixada",
        })
    else:
        txt = raw_bytes.decode("utf-8", errors="replace")
        preview = " ".join(txt.strip().splitlines())[:140]
        pins.insert(0, {
            "uid": pin_uid,
            "hash": h,
            "isImage": False,
            "text": txt,
            "preview": preview or "(texto vazio)",
        })
    save_pins(pins)
    return list_items()


def cmd_delete(uid, raw_line):
    if uid.startswith("pin:"):
        return cmd_pin(uid, raw_line, "false")
    try:
        subprocess.run(
            ["cliphist", "delete"],
            input=(raw_line + "\n").encode("utf-8", errors="surrogateescape"),
            stderr=subprocess.DEVNULL,
            check=False,
        )
    except Exception:
        pass
    return list_items()


def cmd_wipe():
    subprocess.run(["cliphist", "wipe"], stderr=subprocess.DEVNULL, check=False)
    return list_items()


def main():
    if len(sys.argv) < 2:
        print(json.dumps(list_items(), ensure_ascii=False))
        return
    action = sys.argv[1]
    if action == "list":
        print(json.dumps(list_items(), ensure_ascii=False))
    elif action == "decode":
        uid = sys.argv[2] if len(sys.argv) > 2 else ""
        raw = sys.argv[3] if len(sys.argv) > 3 else ""
        print(json.dumps(cmd_decode(uid, raw), ensure_ascii=False))
    elif action == "copy":
        uid = sys.argv[2] if len(sys.argv) > 2 else ""
        raw = sys.argv[3] if len(sys.argv) > 3 else ""
        cmd_copy(uid, raw)
        print("{}")
    elif action == "pin":
        uid = sys.argv[2] if len(sys.argv) > 2 else ""
        raw = sys.argv[3] if len(sys.argv) > 3 else ""
        is_img = sys.argv[4] if len(sys.argv) > 4 else "false"
        print(json.dumps(cmd_pin(uid, raw, is_img), ensure_ascii=False))
    elif action == "delete":
        uid = sys.argv[2] if len(sys.argv) > 2 else ""
        raw = sys.argv[3] if len(sys.argv) > 3 else ""
        print(json.dumps(cmd_delete(uid, raw), ensure_ascii=False))
    elif action == "wipe":
        print(json.dumps(cmd_wipe(), ensure_ascii=False))


if __name__ == "__main__":
    main()
