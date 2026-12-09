"""Test hesaplarının (test_ayse, test_elif, test_deniz) TÜM kombinlerini siler.

Kombinin görseli, puanları ve yorumları da silinir. Hesaplar kalır, yani bu
hesaplarla giriş yapıp kendi fotoğraflarını yükleyebilirsin.
Kullanım:  python3 tools/clear_test_outfits.py          (önce listeler)
           python3 tools/clear_test_outfits.py --sil    (siler)
Geri getirmek için: python3 tools/seed_test_data.py
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seed_test_data import account, _req, FS, USERS

def run_query(parent, coll, field, value, token):
    q = {"structuredQuery": {"from": [{"collectionId": coll}],
         "where": {"fieldFilter": {"field": {"fieldPath": field}, "op": "EQUAL",
                                    "value": {"stringValue": value}}}}}
    r = _req(f"{parent}:runQuery", q, token)
    return [x["document"]["name"] for x in (r if isinstance(r, list) else []) if "document" in x]

def list_sub(docpath, sub, token):
    r = _req(f"{FS}/{docpath}/{sub}?pageSize=300", token=token)
    return [d["name"] for d in r.get("documents", [])]

def main():
    sil = "--sil" in sys.argv
    toplam = 0
    for u in USERS:
        uid, tok = account(u)
        for name in run_query(FS, "outfits", "ownerId", uid, tok):
            oid = name.rsplit("/", 1)[1]
            toplam += 1
            print(("siliniyor: " if sil else "bulundu: ") + f"{oid} (@{u})")
            if not sil:
                continue
            for sub in ("ratings", "comments"):
                for d in list_sub(f"outfits/{oid}", sub, tok):
                    _req(f"https://firestore.googleapis.com/v1/{d}", token=tok, method="DELETE")
            _req(f"{FS}/outfit_images/{oid}", token=tok, method="DELETE")
            r = _req(f"{FS}/outfits/{oid}", token=tok, method="DELETE")
            if "error" in r:
                print("  HATA:", r["error"])
    print(f"{toplam} kombin {'silindi' if sil else 'bulundu (silmek için --sil)'}.")

if __name__ == "__main__":
    main()
