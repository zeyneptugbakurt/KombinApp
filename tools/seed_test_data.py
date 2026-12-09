"""Firebase'e TEST verisi yükler: 3 test hesabı, 6 kombin, puanlar ve yorumlar.

Kullanım (kombin-app klasöründe):
    python3 tools/seed_test_data.py

Sadece Python standart kütüphanesi kullanır. Kombin resimleri basit çizimlerdir
(gerçek fotoğraf değil), macOS'taki `sips` ile JPEG'e çevrilir.
Firestore test modundayken çalışır (her yazma ilgili test hesabının oturumuyla yapılır).
"""
from __future__ import annotations

import base64
import json
import os
import re
import struct
import subprocess
import tempfile
import urllib.request
from datetime import datetime, timedelta, timezone

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OPTIONS = os.path.join(ROOT, "mobile", "lib", "firebase_options.dart")
_opts = open(OPTIONS, encoding="utf-8").read()
API_KEY = re.search(r"apiKey: '([^']+)'", _opts).group(1)
PROJECT = re.search(r"projectId: '([^']+)'", _opts).group(1)
PASSWORD = os.environ.get("KOMBIN_TEST_PASSWORD", "test1234")
DOMAIN = "kombin.app"
FS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"


# ----------------------------------------------------------------- HTTP
def _req(url, body=None, token=None, method=None):
    data = None if body is None else json.dumps(body).encode()
    r = urllib.request.Request(url, data=data, method=method or ("POST" if data else "GET"))
    r.add_header("Content-Type", "application/json")
    if token:
        r.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(r) as resp:
            return json.loads(resp.read() or b"{}")
    except urllib.error.HTTPError as e:
        return {"error": json.loads(e.read() or b"{}").get("error", {"code": e.code})}


def account(username):
    """Hesap yoksa oluşturur, varsa giriş yapar. (uid, idToken) döner."""
    email = f"{username}@{DOMAIN}"
    body = {"email": email, "password": PASSWORD, "returnSecureToken": True}
    r = _req(f"https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={API_KEY}", body)
    if "error" in r:
        r = _req(f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key={API_KEY}", body)
    if "error" in r:
        raise SystemExit(f"{username}: {r['error']}")
    _req(f"https://identitytoolkit.googleapis.com/v1/accounts:update?key={API_KEY}",
         {"idToken": r["idToken"], "displayName": username})
    return r["localId"], r["idToken"]


# ------------------------------------------------------- Firestore değerleri
def val(v):
    if v is None:
        return {"nullValue": None}
    if isinstance(v, bool):
        return {"booleanValue": v}
    if isinstance(v, int):
        return {"integerValue": str(v)}
    if isinstance(v, float):
        return {"doubleValue": v}
    if isinstance(v, datetime):
        return {"timestampValue": v.isoformat().replace("+00:00", "Z")}
    if isinstance(v, str):
        return {"stringValue": v}
    if isinstance(v, list):
        return {"arrayValue": {"values": [val(x) for x in v]}}
    if isinstance(v, dict):
        return {"mapValue": {"fields": {k: val(x) for k, x in v.items()}}}
    raise TypeError(v)


def put(path, fields, token):
    r = _req(f"{FS}/{path}", {"fields": {k: val(v) for k, v in fields.items()}}, token, "PATCH")
    if "error" in r:
        raise SystemExit(f"{path}: {r['error']}")


# ------------------------------------------------------------- Resim çizimi
def draw_outfit(bg, top, bottom, shoes, w=450, h=600):
    """Düz zemin üzerinde üst + alt + ayakkabı çizer, JPEG baytı döner."""
    px = [[bg] * w for _ in range(h)]

    def rect(x0, y0, x1, y1, c):
        for y in range(max(0, y0), min(h, y1)):
            row = px[y]
            for x in range(max(0, x0), min(w, x1)):
                row[x] = c

    def ellipse(cx, cy, rx, ry, c):
        for y in range(cy - ry, cy + ry):
            for x in range(cx - rx, cx + rx):
                if 0 <= x < w and 0 <= y < h and ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    px[y][x] = c

    # Üst: gövde + kollar
    rect(150, 60, 300, 230, top)
    rect(100, 60, 150, 170, top)
    rect(300, 60, 350, 170, top)
    rect(195, 55, 255, 75, bg)  # yaka
    # Alt: pantolon/etek
    rect(160, 250, 290, 300, bottom)
    rect(160, 300, 218, 470, bottom)
    rect(232, 300, 290, 470, bottom)
    # Ayakkabılar
    ellipse(180, 520, 38, 18, shoes)
    ellipse(270, 520, 38, 18, shoes)

    # 24-bit BMP yaz, sips ile JPEG'e çevir
    pad = (4 - (w * 3) % 4) % 4
    raw = b"".join(
        b"".join(bytes((c[2], c[1], c[0])) for c in px[y]) + b"\0" * pad for y in range(h - 1, -1, -1)
    )
    bmp = b"BM" + struct.pack("<IHHI", 54 + len(raw), 0, 0, 54) + struct.pack(
        "<IiiHHIIiiII", 40, w, h, 1, 24, 0, len(raw), 2835, 2835, 0, 0) + raw
    with tempfile.TemporaryDirectory() as d:
        src, dst = os.path.join(d, "a.bmp"), os.path.join(d, "a.jpg")
        open(src, "wb").write(bmp)
        subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "70", src, "--out", dst],
                       check=True, capture_output=True)
        return open(dst, "rb").read()


def hexc(s):
    return tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))


# ------------------------------------------------------------------ Veri
USERS = ["test_ayse", "test_elif", "test_deniz"]

OUTFITS = [
    ("test_ayse", "Bahar için pastel ofis kombini 🌸", ["ofis", "bahar", "pastel"],
     ("#FFF4F6", "#F3B6C6", "#F6E7B0", "#FFFFFF"),
     [("ust", "Pembe saten gömlek", "Örnek Mağaza", "https://example.com/urun/pembe-gomlek"),
      ("alt", "Krem kumaş pantolon", None, None),
      ("ayakkabi", "Beyaz sneaker", "Örnek Mağaza", None)]),
    ("test_ayse", "Hafta sonu kahve buluşması", ["casual", "haftasonu"],
     ("#F7F3EA", "#FFFFFF", "#7FA7D6", "#C9A27E"),
     [("ust", "Beyaz basic tişört", None, None),
      ("alt", "Mom jean", "Örnek Mağaza", "https://example.com/urun/mom-jean"),
      ("ayakkabi", "Taba loafer", None, None)]),
    ("test_elif", "Okul için rahat ve şık ✨", ["okul", "sonbahar"],
     ("#FDF8EF", "#C8D5B9", "#4A4A4A", "#2B2B2B"),
     [("ust", "Mint örgü kazak", "Örnek Mağaza", "https://example.com/urun/mint-kazak"),
      ("alt", "Siyah straight pantolon", None, None)]),
    ("test_elif", "Akşam yemeği için sade siyah-beyaz", ["aksam", "minimal"],
     ("#FFFDF9", "#1F1F1F", "#F2F2F2", "#1F1F1F"),
     [("ust", "Siyah crop bluz", None, None),
      ("alt", "Beyaz midi etek", "Örnek Mağaza", None),
      ("ayakkabi", "Siyah topuklu", None, None)]),
    ("test_deniz", "Yaz tatili kombinim 🌊", ["yaz", "tatil"],
     ("#FFF9E8", "#F9D976", "#9EC9E2", "#F4E1C1"),
     [("ust", "Sarı keten gömlek", "Örnek Mağaza", "https://example.com/urun/sari-keten"),
      ("alt", "Açık mavi şort", None, None),
      ("ayakkabi", "Hasır espadril", None, None)]),
    ("test_deniz", "Kış için katmanlı kombin", ["kis", "katman"],
     ("#F5F1EC", "#8C6E5D", "#3E4C59", "#3A2E2A"),
     [("dis_giyim", "Kahverengi kaban", None, None),
      ("alt", "Lacivert jean", "Örnek Mağaza", "https://example.com/urun/lacivert-jean"),
      ("ayakkabi", "Kahve bot", None, None)]),
]

# (puanlayan, kombin sırası, puan)
RATINGS = [
    ("test_elif", 0, 4.5), ("test_deniz", 0, 4.0),
    ("test_elif", 1, 3.5), ("test_deniz", 1, 5.0),
    ("test_ayse", 2, 4.5), ("test_deniz", 2, 3.0),
    ("test_ayse", 3, 5.0), ("test_deniz", 3, 4.5),
    ("test_ayse", 4, 4.0), ("test_elif", 4, 3.5),
    ("test_ayse", 5, 2.5), ("test_elif", 5, 4.0),
]

# (yorumlayan, kombin sırası, metin)
COMMENTS = [
    ("test_elif", 0, "Renkler çok uyumlu, gömleği çok sevdim!"),
    ("test_deniz", 2, "Mint kazak harika durmuş 💚"),
    ("test_ayse", 4, "Tam tatil havası, espadriller çok tatlı."),
    ("test_elif", 5, "Kaban rengi çok güzel, nereden aldın?"),
]


def main():
    tokens, uids = {}, {}
    for u in USERS:
        uids[u], tokens[u] = account(u)
        put(f"users/{uids[u]}", {"username": u, "photoBase64": None,
                                 "createdAt": datetime.now(timezone.utc)}, tokens[u])
        print("hesap hazır:", u)

    now = datetime.now(timezone.utc)
    ids = []
    for i, (owner, desc, tags, colors, items) in enumerate(OUTFITS):
        oid = f"test_kombin_{i + 1}"
        ids.append(oid)
        jpg = draw_outfit(*[hexc(c) for c in colors])
        tok, uid = tokens[owner], uids[owner]
        put(f"outfit_images/{oid}", {"ownerId": uid, "data": base64.b64encode(jpg).decode()}, tok)
        rs = [r for r in RATINGS if r[1] == i]
        put(f"outfits/{oid}", {
            "ownerId": uid, "ownerName": owner, "imageUrl": None,
            "description": desc + " (test verisi)", "tags": tags,
            "items": [{"category": c, "name": n, "storeName": s, "link": l,
                       "source": "user", "confidence": None} for c, n, s, l in items],
            "ratingSum": float(sum(r[2] for r in rs)), "ratingCount": len(rs),
            "commentCount": sum(1 for c in COMMENTS if c[1] == i), "saveCount": 0,
            "ai": None, "aiStatus": "pending",
            "createdAt": now - timedelta(hours=6 - i),
        }, tok)
        print(f"kombin yüklendi: {oid} ({len(jpg) // 1024} KB)")

    for rater, i, v in RATINGS:
        put(f"outfits/{ids[i]}/ratings/{uids[rater]}", {"value": v, "updatedAt": now}, tokens[rater])
    for n, (who, i, text) in enumerate(COMMENTS):
        put(f"outfits/{ids[i]}/comments/test_yorum_{n + 1}", {
            "userId": uids[who], "userName": who, "text": text, "createdAt": now}, tokens[who])
    print("puanlar ve yorumlar eklendi.")


if __name__ == "__main__":
    main()
