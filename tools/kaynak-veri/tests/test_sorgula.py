import json
import sqlite3
import subprocess
import sys
import unittest
from pathlib import Path

import yaml

KOK = Path(__file__).resolve().parents[1]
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
                "obd_kodlari",
                "obd_pidleri",
                "yag_filtreleri",
                "filtre_setleri",
                "veri_kaynaklari",
            }
            self.assertTrue(beklenen.issubset(tablolar))

            arac_n = conn.execute("SELECT COUNT(*) FROM arac_motorlari").fetchone()[0]
            obd_n = conn.execute("SELECT COUNT(*) FROM obd_kodlari").fetchone()[0]
            filtre_n = conn.execute("SELECT COUNT(*) FROM yag_filtreleri").fetchone()[0]
            self.assertGreater(arac_n, 25000)
            self.assertGreater(obd_n, 8000)
            self.assertGreater(filtre_n, 10000)
        finally:
            conn.close()

    def test_arac_yaml_ciktisi_gecerli_ve_kaynakli(self) -> None:
        sonuc = _calistir("arac", "--marka", "renault", "--model", "clio", "--yaml", "--limit", "5")
        self.assertIn("kaynak:", sonuc.stdout)
        veri = yaml.safe_load(sonuc.stdout)
        self.assertIsInstance(veri, list)
        self.assertEqual(veri[0]["slug"], "renault")
        self.assertEqual(veri[0]["modeller"][0]["slug"], "clio")

    def test_obd_ve_guvenlik_siniri(self) -> None:
        p0420 = _calistir("obd", "P0420", "--json")
        kayitlar = json.loads(p0420.stdout)
        self.assertEqual(len(kayitlar), 1)
        self.assertEqual(kayitlar[0]["code"], "P0420")
        self.assertEqual(kayitlar[0]["projectalpha_kategori"], "tamir-motor")

        # Airbag / SRS kodu: zorluk=3, kendin_yap kesinlikle false / 0 olmalı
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


if __name__ == "__main__":
    unittest.main()
