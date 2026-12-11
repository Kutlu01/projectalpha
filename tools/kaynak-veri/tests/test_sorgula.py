import json
import sqlite3
import subprocess
import sys
import unittest
from pathlib import Path

import yaml

KOK = Path(__file__).resolve().parents[1]
REPO_KOKU = KOK.parents[1]
DB_YOLU = KOK / "otomotiv_kaynak.sqlite"
SORGULA = KOK / "sorgula.py"


def _calistir(*argumanlar: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, str(SORGULA), *argumanlar],
        capture_output=True,
        text=True,
        encoding="utf-8",
        check=True,
    )


class TestKaynakVeritabani(unittest.TestCase):
    def test_tablolar_ve_satir_esikleri(self) -> None:
        self.assertTrue(DB_YOLU.exists(), f"SQLite dosyası bulunamadı: {DB_YOLU}")
        conn = sqlite3.connect(f"file:{DB_YOLU}?mode=ro", uri=True)
        try:
            tablolar = {
                r[0]
                for r in conn.execute("SELECT name FROM sqlite_master WHERE type='table'")
            }
            beklenen = {
                "arac_motorlari",
                "arac_katalogu",
                "elektrikli_araclar",
                "turkiye_ilk100",
                "obd_kodlari",
                "obd_pidleri",
                "yag_filtreleri",
                "filtre_setleri",
                "veri_kaynaklari",
            }
            self.assertTrue(beklenen.issubset(tablolar))

            self.assertGreater(conn.execute("SELECT COUNT(*) FROM arac_motorlari").fetchone()[0], 15000)
            self.assertGreater(conn.execute("SELECT COUNT(*) FROM obd_kodlari").fetchone()[0], 8000)
            self.assertGreater(conn.execute("SELECT COUNT(*) FROM yag_filtreleri").fetchone()[0], 5000)
            self.assertGreater(conn.execute("SELECT COUNT(*) FROM arac_katalogu").fetchone()[0], 3000)
            self.assertGreater(conn.execute("SELECT COUNT(*) FROM elektrikli_araclar").fetchone()[0], 300)
            self.assertEqual(conn.execute("SELECT COUNT(*) FROM turkiye_ilk100").fetchone()[0], 100)

            # Sadeleştirme: yalnız Türkiye ilk 100 markaları ve 2000 sonrası nesiller kalır, ABD nesilleri atılır.
            tr_markalar = {r[0] for r in conn.execute("SELECT gor3a_marka_slug FROM turkiye_ilk100")}
            disarida = conn.execute(
                "SELECT COUNT(*) FROM arac_motorlari WHERE gen_year_end < 2000 OR generation LIKE '%(US)%'"
            ).fetchone()[0]
            self.assertEqual(disarida, 0)
            arac_markalari = {r[0] for r in conn.execute("SELECT DISTINCT make_slug FROM arac_motorlari")}
            self.assertTrue(tr_markalar - {"togg"} <= arac_markalari | {"togg"})
            self.assertLess(DB_YOLU.stat().st_size, 28 * 1024 * 1024)
        finally:
            conn.close()

    def test_arac_ve_alias_sorgulari(self) -> None:
        sonuc = _calistir("arac", "--marka", "renault", "--model", "clio", "--yaml", "--limit", "5")
        self.assertIn("kaynak:", sonuc.stdout)
        veri = yaml.safe_load(sonuc.stdout)
        self.assertIsInstance(veri, list)
        self.assertEqual(veri[0]["slug"], "renault")

        # Bölgesel ad eşleştirmesi: fiat/egea -> fiat/tipo üzerinden sonuç dönmeli
        egea = json.loads(_calistir("arac", "--marka", "fiat", "--model", "egea", "--json", "--limit", "5").stdout)
        self.assertGreater(len(egea), 0)

    def test_ilk100_ve_ev_komutlari(self) -> None:
        tr100 = json.loads(_calistir("ilk100", "--json").stdout)
        self.assertEqual(len(tr100), 100)

        ev = json.loads(_calistir("ev", "--marka", "tesla", "--model", "model-y", "--json").stdout)
        self.assertGreater(len(ev), 0)
        self.assertTrue(any(r.get("battery_net_kwh") or r.get("battery_gross_kwh") for r in ev))

    def test_obd_ve_guvenlik_siniri(self) -> None:
        p0420 = json.loads(_calistir("obd", "P0420", "--json").stdout)
        self.assertEqual(len(p0420), 1)
        self.assertEqual(p0420[0]["projectalpha_kategori"], "tamir-motor")

        b0001_json = json.loads(_calistir("obd", "B0001", "--json").stdout)
        self.assertEqual(b0001_json[0]["projectalpha_zorluk"], 3)
        self.assertEqual(b0001_json[0]["projectalpha_kendin_yap"], 0)

        b0001_yaml = yaml.safe_load(_calistir("obd", "B0001", "--yaml").stdout)
        self.assertEqual(b0001_yaml["durum"], "taslak")
        self.assertTrue(b0001_yaml["kaynaklar"])
        self.assertTrue(b0001_yaml["akis"]["cevaplar"][0]["ustaya_git"])

    def test_filtre_eslesmeleri(self) -> None:
        sonuc = _calistir("filtre", "--marka", "toyota", "--model", "corolla", "--yil", "2020", "--json")
        satirlar = json.loads(sonuc.stdout)
        self.assertGreater(len(satirlar), 0)
        self.assertEqual(satirlar[0]["make_slug"], "toyota")
        self.assertTrue(any(satirlar[0].get(k) for k in ("wix", "mobil1", "kn", "microgard")))

    def test_araclar_yaml_tam_sema_dogrulamasi(self) -> None:
        """tools/content (yukle.dart + kontrol.dart) kurallarını content/araclar.yaml üzerinde doğrular."""
        araclar_path = REPO_KOKU / "content" / "araclar.yaml"
        veri = yaml.safe_load(araclar_path.read_text(encoding="utf-8"))

        self.assertEqual(set(veri.keys()), {"motor_aileleri", "markalar"})
        izinli_yakit = {"benzin", "dizel", "hibrit", "elektrik", "lpg"}
        izinli_sanziman = {"manuel", "otomatik", "cvt", "edc"}
        izinli_govde = {"sedan", "hatchback", "suv", "sw"}

        aile_kodlari: set[str] = set()
        for f in veri["motor_aileleri"]:
            self.assertTrue(set(f.keys()).issubset({"kod", "ad", "yakit"}))
            self.assertIn(f["yakit"], izinli_yakit)
            self.assertNotIn(f["kod"], aile_kodlari, f"Tekrarlanan motor ailesi: {f['kod']}")
            aile_kodlari.add(f["kod"])

        marka_sluglari: set[str] = set()
        motor_sluglari: set[str] = set()
        model_sayisi = 0
        yayinda_modeller: set[str] = set()
        var_olan_kapsamlar: dict[str, set[str]] = {
            "marka": set(),
            "model": set(),
            "nesil": set(),
            "motor_ailesi": set(aile_kodlari),
            "motor": set(),
        }

        for b in veri["markalar"]:
            self.assertTrue(set(b.keys()).issubset({"slug", "ad", "sira", "yayinda", "modeller"}))
            self.assertIsInstance(b["slug"], str)
            self.assertIsInstance(b["ad"], str)
            self.assertNotIn(b["slug"], marka_sluglari, f"Tekrarlanan marka: {b['slug']}")
            marka_sluglari.add(b["slug"])
            var_olan_kapsamlar["marka"].add(b["slug"])
            b_yayinda = b.get("yayinda", True)

            model_sluglari: set[str] = set()
            for m in b["modeller"]:
                model_sayisi += 1
                self.assertTrue(set(m.keys()).issubset({"slug", "ad", "sira", "yayinda", "nesiller"}))
                self.assertIsInstance(m["slug"], str)
                self.assertIsInstance(m["ad"], str)
                self.assertNotIn(m["slug"], model_sluglari, f"Tekrarlanan model: {b['slug']}/{m['slug']}")
                model_sluglari.add(m["slug"])
                var_olan_kapsamlar["model"].add(f"{b['slug']}/{m['slug']}")
                m_yayinda = b_yayinda and m.get("yayinda", True)
                if m_yayinda:
                    yayinda_modeller.add(f"{b['slug']}/{m['slug']}")

                nesil_sluglari: set[str] = set()
                for n in m["nesiller"]:
                    self.assertTrue(set(n.keys()).issubset({"slug", "ad", "yil_baslangic", "yil_bitis", "govde", "yayinda", "motorlar"}))
                    self.assertIsInstance(n["slug"], str)
                    self.assertIsInstance(n["ad"], str)
                    self.assertIsInstance(n["yil_baslangic"], int)
                    if "yil_bitis" in n and n["yil_bitis"] is not None:
                        self.assertGreaterEqual(n["yil_bitis"], n["yil_baslangic"])
                    for g in n.get("govde", []):
                        self.assertIn(g, izinli_govde)
                    self.assertNotIn(n["slug"], nesil_sluglari)
                    nesil_sluglari.add(n["slug"])
                    var_olan_kapsamlar["nesil"].add(f"{b['slug']}/{m['slug']}/{n['slug']}")

                    for e in n["motorlar"]:
                        self.assertTrue(set(e.keys()).issubset({"slug", "ad", "aile", "guc_hp", "sanziman", "yayinda", "degerler"}))
                        self.assertIsInstance(e["slug"], str)
                        self.assertIsInstance(e["ad"], str)
                        self.assertIn(e["aile"], aile_kodlari, f"Bilinmeyen aile: {e['aile']}")
                        if "sanziman" in e and e["sanziman"] is not None:
                            self.assertIn(e["sanziman"], izinli_sanziman)
                        self.assertNotIn(e["slug"], motor_sluglari, f"Tekrarlanan motor: {e['slug']}")
                        motor_sluglari.add(e["slug"])
                        var_olan_kapsamlar["motor"].add(e["slug"])

                        anahtarlar: set[str] = set()
                        for d in e.get("degerler", []):
                            self.assertTrue(set(d.keys()).issubset({"anahtar", "deger", "birim", "kaynak"}))
                            self.assertNotIn(d["anahtar"], anahtarlar)
                            anahtarlar.add(d["anahtar"])
                            self.assertTrue(str(d.get("kaynak", "")).strip(), f"Kaynaksız değer: {e['slug']}.{d['anahtar']}")

        self.assertEqual(model_sayisi, 100)
        self.assertEqual(
            yayinda_modeller,
            {"renault/clio", "renault/megane", "fiat/egea", "toyota/corolla"},
        )

        # Mevcut rehberler ve ışık notlarındaki kapsam referanslarının kırılmadığını doğrula
        for yaml_dosya in sorted((REPO_KOKU / "content" / "rehberler").glob("*.yaml")):
            r = yaml.safe_load(yaml_dosya.read_text(encoding="utf-8"))
            for k in r.get("uygulanir", []):
                if "hepsi" in k:
                    continue
                tur, ref = next(iter(k.items()))
                self.assertIn(ref, var_olan_kapsamlar[tur], f"{yaml_dosya.name}: {tur}={ref}")

        for yaml_dosya in sorted((REPO_KOKU / "content" / "isiklar").glob("*.yaml")):
            i = yaml.safe_load(yaml_dosya.read_text(encoding="utf-8"))
            for n in i.get("notlar", []):
                for key in ("marka", "model", "nesil", "motor_ailesi", "motor"):
                    if key in n:
                        self.assertIn(n[key], var_olan_kapsamlar[key], f"{yaml_dosya.name}: {key}={n[key]}")


if __name__ == "__main__":
    unittest.main()
