import copy
import re
import sqlite3
import sys
import unittest
from pathlib import Path

import yaml

KOK = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(KOK))

import eski_nesiller as e  # noqa: E402

YENI = {tuple(p.strip() for p in s.split(" | ")[:2]) for s in e.NESILLER.strip().splitlines()}


class TestMotorAdi(unittest.TestCase):
    def test_adlar(self) -> None:
        for etiket, cc, hp, yakit, sanziman, marka, beklenen in [
            ("1.6L TDI Start/Stop 7AT FWD (105 HP)", 1598, 105, "dizel", "otomatik", "volkswagen", "1.6 TDI 105 hp Otomatik"),
            ("1.4L TSI 4MOTION 6MT (160 HP)", 1390, 160, "benzin", "manuel", "volkswagen", "1.4 TSI 160 hp"),
            ("1.5d dCi 5MT FWD (85 HP)", 1461, 85, "dizel", "manuel", "renault", "1.5 dCi 85 hp"),
            ("320xd 6AT AWD (184 HP)", 1995, 184, "dizel", "otomatik", "bmw", "320d 184 hp Otomatik"),
            ("325ti 5MT RWD (192 HP)", 2494, 192, "benzin", "manuel", "bmw", "325i 192 hp"),
            ("C 220 CDI BlueEFFICIENCY 6MT RWD (170 HP)", 2143, 170, "dizel", "manuel", "mercedes-benz", "C 220 CDI 170 hp"),
            ("180 K BlueEFFICIENCY 5AT RWD (156 HP)", 1597, 156, "benzin", "otomatik", "mercedes-benz", "C 180 Kompressor 156 hp Otomatik"),
            ("1.4LecoFLEX LPG 5MT FWD (90 HP)", 1398, 90, "lpg", "manuel", "opel", "1.4 LPG 90 hp"),
            ("Si 1.5L 6MT FWD (205 HP)", 1498, 205, "benzin", "manuel", "honda", "1.5 Si 205 hp"),
            ("2.0L 8V 5MT FWD (136 HP)", 1998, 136, "dizel", "manuel", "ford", "2.0 8V Dizel 136 hp"),
        ]:
            with self.subTest(etiket):
                self.assertEqual(e.motor_adi(etiket, cc, hp, yakit, sanziman, marka), beklenen)

    def test_yakit_etiketle_sinanir(self) -> None:
        self.assertEqual(e.yakit_duzelt("1.6L T-GDI 2WD 6MT (177 HP)", "Gasoline", "benzin"), "benzin")
        self.assertEqual(e.yakit_duzelt("2.0L TDI 6MT (150 HP)", "Gasoline", "benzin"), "dizel")
        self.assertEqual(e.yakit_duzelt("520d MHEV 8AT RWD (197 HP)", "Mild Hybrid Diesel", "hibrit"), "dizel")
        self.assertEqual(e.yakit_duzelt("2.0L GTDI EcoBoost 6MT (250 HP)", "Gasoline", "benzin"), "benzin")
        self.assertIsNone(e.yakit_duzelt("1.6L 16V 5MT FWD (128 HP)", "Diesel", "dizel"))
        self.assertIsNone(e.yakit_duzelt("1.4L TGI 6MT FWD (110 HP)", "Natural Gas", "benzin"))


class TestUygula(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        tum = yaml.load(e.ARACLAR_YAML.read_text(encoding="utf-8"), Loader=yaml.CSafeLoader)
        # Betik uygulanmış olsa da aynı başlangıçtan sınanır: tablodaki nesiller çıkarılır.
        cls.once = copy.deepcopy(tum)
        for b in cls.once["markalar"]:
            for m in b["modeller"]:
                m["nesiller"] = [n for n in m["nesiller"] if (f"{b['slug']}/{m['slug']}", n["slug"]) not in YENI]
        cls.sonra = copy.deepcopy(cls.once)
        conn = sqlite3.connect(f"file:{e.DB_YOLU}?mode=ro", uri=True)
        conn.row_factory = sqlite3.Row
        cls.eklenen = e.uygula(cls.sonra, conn)
        cls.ikinci = e.uygula(copy.deepcopy(cls.sonra), conn)
        conn.close()
        cls.dosya = tum

    def _nesiller(self, agac):
        return {
            (f"{b['slug']}/{m['slug']}", n["slug"]): n for b in agac["markalar"] for m in b["modeller"] for n in m["nesiller"]
        }

    def test_mevcut_nesiller_degismez(self) -> None:
        sonra = self._nesiller(self.sonra)
        for k, n in self._nesiller(self.once).items():
            self.assertEqual(sonra[k], n, k)

    def _araliksiz(self, agac):
        """Bakım aralıkları betikten değil, sonradan üreticinin sayfasından eklenir; karşılaştırmaya girmez."""
        nesiller = copy.deepcopy(self._nesiller(agac))
        for n in nesiller.values():
            for m in n["motorlar"]:
                kalan = [d for d in m.pop("degerler", []) if not d["anahtar"].startswith("bakim_araligi_")]
                if kalan:
                    m["degerler"] = kalan
        return nesiller

    def test_dosya_betigin_ciktisidir(self) -> None:
        self.assertEqual(self._araliksiz(self.dosya), self._araliksiz(self.sonra))

    def test_sonradan_eklenen_aralik_kaynaklidir(self) -> None:
        for k, n in self._nesiller(self.dosya).items():
            for m in n["motorlar"]:
                for d in m.get("degerler", []):
                    if d["anahtar"].startswith("bakim_araligi_"):
                        self.assertTrue(d["kaynak"].startswith("https://"), (k, m["slug"]))

    def test_tablodaki_her_nesil_eklenir_ve_ikinci_calisma_bir_sey_eklemez(self) -> None:
        self.assertEqual(len(self.eklenen), len(YENI))
        self.assertEqual(self.ikinci, [])

    def test_motorlar_gecerli(self) -> None:
        aileler = {a["kod"] for a in self.sonra["motor_aileleri"]}
        sluglar = [m["slug"] for n in self._nesiller(self.sonra).values() for m in n["motorlar"]]
        self.assertEqual(len(sluglar), len(set(sluglar)))
        for k, n in self._nesiller(self.sonra).items():
            if k not in YENI:
                continue
            adlar = [m["ad"] for m in n["motorlar"]]
            self.assertEqual(len(adlar), len(set(adlar)), k)
            self.assertLess(n["yil_baslangic"], n.get("yil_bitis", 2100), k)
            for m in n["motorlar"]:
                self.assertRegex(m["slug"], r"^[a-z0-9]+(-[a-z0-9]+)*$")
                self.assertRegex(m["ad"], r"\d+ hp( Otomatik| CVT| EDC)?$")
                self.assertNotRegex(m["ad"], re.compile(r"fwd|awd|4motion|xdrive|start|\bLPG LPG\b", re.I))
                self.assertIn(m["aile"], aileler)
                for d in m.get("degerler", []):
                    self.assertTrue(d["kaynak"])


if __name__ == "__main__":
    unittest.main()
