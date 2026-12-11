#!/usr/bin/env python3
"""projectalpha için açık kaynak otomotiv referans veritabanını sorgular.

Harici bağımlılık gerektirmez; yalnızca Python 3 standart kütüphanesi kullanır.

Örnekler:
  python3 tools/kaynak-veri/sorgula.py ozet
  python3 tools/kaynak-veri/sorgula.py arac --marka renault --model clio --yil 2020
  python3 tools/kaynak-veri/sorgula.py arac --marka hyundai --model i20 --yaml
  python3 tools/kaynak-veri/sorgula.py obd P0420 --yaml
  python3 tools/kaynak-veri/sorgula.py obd "overheating coolant" --kendin-yap
  python3 tools/kaynak-veri/sorgula.py filtre --marka toyota --model corolla --yil 2020
"""

from __future__ import annotations

import argparse
import json
import re
import sqlite3
import sys
import unicodedata
from pathlib import Path
from typing import Any

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

DB_YOLU = Path(__file__).resolve().parent / "otomotiv_kaynak.sqlite"
GOR3A_KAYNAK = "https://github.com/gor3a/vehicle-makes-models (ODbL-1.0)"

TR_HARF = str.maketrans({
    "ç": "c", "Ç": "c",
    "ğ": "g", "Ğ": "g",
    "ı": "i", "İ": "i",
    "ö": "o", "Ö": "o",
    "ş": "s", "Ş": "s",
    "ü": "u", "Ü": "u",
})


def slugify(metin: str | None) -> str:
    if not metin:
        return ""
    s = metin.translate(TR_HARF)
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode("ascii")
    s = s.lower().strip()
    s = re.sub(r"[^a-z0-9]+", "-", s)
    return s.strip("-")


def yaml_str(val: Any) -> str:
    s = str(val).replace('"', '\\"').replace("\n", " ")
    return f'"{s}"'


def baglan() -> sqlite3.Connection:
    if not DB_YOLU.exists():
        print(
            f"Hata: Veritabanı bulunamadı: {DB_YOLU}\n"
            "Önce şu komutu çalıştırın: python3 tools/kaynak-veri/indir_ve_kur.py",
            file=sys.stderr,
        )
        raise SystemExit(2)
    conn = sqlite3.connect(f"file:{DB_YOLU}?mode=ro", uri=True)
    conn.row_factory = sqlite3.Row
    return conn


def komut_ozet(conn: sqlite3.Connection, json_cikti: bool) -> int:
    kaynaklar = [dict(r) for r in conn.execute("SELECT * FROM veri_kaynaklari ORDER BY id")]
    sayilar = {
        "arac_motorlari": conn.execute("SELECT COUNT(*) FROM arac_motorlari").fetchone()[0],
        "markalar": conn.execute("SELECT COUNT(DISTINCT make_slug) FROM arac_motorlari").fetchone()[0],
        "modeller": conn.execute("SELECT COUNT(DISTINCT make_slug || '/' || model_slug) FROM arac_motorlari").fetchone()[0],
        "obd_kodlari": conn.execute("SELECT COUNT(*) FROM obd_kodlari").fetchone()[0],
        "obd_pidleri": conn.execute("SELECT COUNT(*) FROM obd_pidleri").fetchone()[0],
        "yag_filtreleri": conn.execute("SELECT COUNT(*) FROM yag_filtreleri").fetchone()[0],
        "arac_katalogu_binek": conn.execute("SELECT COUNT(*) FROM arac_katalogu WHERE kind='car'").fetchone()[0],
        "arac_katalogu_ticari": conn.execute("SELECT COUNT(*) FROM arac_katalogu WHERE kind='van'").fetchone()[0],
        "elektrikli_araclar": conn.execute("SELECT COUNT(*) FROM elektrikli_araclar").fetchone()[0],
        "turkiye_ilk100": conn.execute("SELECT COUNT(*) FROM turkiye_ilk100").fetchone()[0],
        "kanonik_marka": conn.execute("SELECT COUNT(DISTINCT marka_slug) FROM marka_model_katalogu").fetchone()[0],
        "kanonik_model": conn.execute("SELECT COUNT(*) FROM marka_model_katalogu").fetchone()[0],
    }
    tr_markalar = [
        dict(r)
        for r in conn.execute(
            """
            SELECT make, make_slug,
                   COUNT(DISTINCT model_slug) AS model_sayisi,
                   COUNT(DISTINCT generation) AS nesil_sayisi,
                   COUNT(*) AS motor_sayisi
            FROM arac_motorlari
            WHERE make_slug IN (
                'renault','fiat','toyota','volkswagen','hyundai','ford','peugeot',
                'citroen','opel','dacia','honda','skoda','seat','kia','nissan','suzuki'
            )
            GROUP BY make_slug
            ORDER BY motor_sayisi DESC
            """
        )
    ]

    if json_cikti:
        print(json.dumps({"sayilar": sayilar, "kaynaklar": kaynaklar, "turkiye_markalari": tr_markalar}, ensure_ascii=False, indent=2))
        return 0

    boyut_mb = DB_YOLU.stat().st_size / (1024 * 1024)
    print(f"Otomotiv Referans Veritabanı: {DB_YOLU.name} ({boyut_mb:.2f} MB)")
    print(
        f"Toplam: {sayilar['kanonik_marka']} kanonik marka / {sayilar['kanonik_model']} model | "
        f"{sayilar['arac_motorlari']:,} ham motor ({sayilar['markalar']} marka, "
        f"{sayilar['modeller']:,} model) | {sayilar['arac_katalogu_binek']:,}+{sayilar['arac_katalogu_ticari']:,} katalog | "
        f"{sayilar['elektrikli_araclar']:,} EV | {sayilar['obd_kodlari']:,} OBD-II | {sayilar['yag_filtreleri']:,} filtre"
    )
    print("\nVeri Kaynakları:")
    for k in kaynaklar:
        atif = "Atıf gerekir" if k["atif_gerekli"] else "Atıf gerekmez"
        print(f"  - {k['ad']} ({k['surum']}) [{k['lisans']} | {atif}] -> {k['kayit_sayisi']:,} kayıt")
    print("\nTürkiye'de Yaygın Markalar (arac_motorlari):")
    for m in tr_markalar:
        print(f"  - {m['make']} ({m['make_slug']}): {m['model_sayisi']} model, {m['nesil_sayisi']} nesil, {m['motor_sayisi']} motor")
    return 0


def motor_slug_oner(make_slug: str, model_slug: str, nesil_slug: str, label: str, power_hp: int | None) -> str:
    parcalar = [make_slug, model_slug]
    if nesil_slug and not nesil_slug.startswith(model_slug):
        parcalar.append(nesil_slug)
    else:
        parcalar.append(nesil_slug or model_slug)
    kisa = re.sub(r"[^a-z0-9]+", "", slugify(label.split("(")[0]))[:12]
    ham = f"{parcalar[0]}-{parcalar[-1]}-{kisa}"
    if power_hp:
        ham = f"{ham}-{power_hp}"
    return re.sub(r"-+", "-", ham).strip("-")


def arac_yaml_yaz(satirlar: list[dict[str, Any]]) -> None:
    if not satirlar:
        print("# Eşleşen araç/motor bulunamadı.")
        return

    ilk = satirlar[0]
    print(f"# Açık kaynak taslağı ({GOR3A_KAYNAK})")
    print("# DİKKAT: Yağ viskozitesi, yağ onay kodu, yağ miktarı ve bakım aralığı burada yer almaz;")
    print("# aracın resmi kılavuzu/üretici kataloğu ile doğrulanıp kaynaklı eklenmelidir.")
    print(f"  - slug: {ilk['make_slug']}")
    print(f"    ad: {yaml_str(ilk['make'])}")
    print("    yayinda: false")
    print("    modeller:")
    print(f"      - slug: {ilk['model_slug']}")
    print(f"        ad: {yaml_str(ilk['model'])}")
    print("        yayinda: false")
    print("        nesiller:")

    gruplar: dict[tuple[str, int | None, int | None], list[dict[str, Any]]] = {}
    for r in satirlar:
        anahtar = (r["generation"], r["gen_year_start"], r["gen_year_end"])
        gruplar.setdefault(anahtar, []).append(r)

    for (gen_name, ys, ye), motorlar in gruplar.items():
        g_slug = slugify(re.sub(r"\([^)]*\)", "", gen_name)) or ilk["model_slug"]
        if ys:
            g_slug = f"{g_slug}-{ys}"
        govdeler = sorted({m["projectalpha_govde"] for m in motorlar if m.get("projectalpha_govde")})
        print(f"          - slug: {g_slug}")
        print(f"            ad: {yaml_str(gen_name)}")
        if ys:
            print(f"            yil_baslangic: {ys}")
        if ye:
            print(f"            yil_bitis: {ye}")
        if govdeler:
            print(f"            govde: [{', '.join(govdeler)}]")
        print("            yayinda: false")
        print("            motorlar:")
        gorulen_slug: set[str] = set()
        for m in motorlar:
            mslug = motor_slug_oner(m["make_slug"], m["model_slug"], g_slug, m["engine_label"], m.get("power_hp"))
            if mslug in gorulen_slug:
                mslug = f"{mslug}-{m['id']}"
            gorulen_slug.add(mslug)
            print(f"              - slug: {mslug}")
            print(f"                ad: {yaml_str(m['engine_label'])}")
            print(f"                aile: {yaml_str('TANIMLANACAK_' + m['projectalpha_yakit'].upper())}")
            if m.get("power_hp"):
                print(f"                guc_hp: {m['power_hp']}")
            if m.get("projectalpha_sanziman"):
                print(f"                sanziman: {m['projectalpha_sanziman']}")
            print("                yayinda: false")
            degerler: list[tuple[str, str, str | None]] = []
            if m.get("torque_nm"):
                degerler.append(("tork", str(m["torque_nm"]), "Nm"))
            if m.get("tire_size"):
                degerler.append(("lastik_olcusu", str(m["tire_size"]), None))
            if m.get("fuel_capacity_l"):
                degerler.append(("yakit_deposu", f"{m['fuel_capacity_l']:g}", "L"))
            if degerler:
                print("                degerler:")
                for anahtar_d, val_d, birim_d in degerler:
                    print(f"                  - anahtar: {anahtar_d}")
                    print(f"                    deger: {yaml_str(val_d)}")
                    if birim_d:
                        print(f"                    birim: {birim_d}")
                    print(f"                    kaynak: {yaml_str(GOR3A_KAYNAK)}")


def _eslesen_aliaslar(conn: sqlite3.Connection, marka: str | None, model: str | None) -> list[tuple[str, str]]:
    if not (marka and model):
        return []
    ms, mds = slugify(marka), slugify(model)
    ciftler = conn.execute(
        """
        SELECT DISTINCT gor3a_marka_slug, gor3a_model_slug
        FROM turkiye_ilk100
        WHERE marka_slug = ? AND model_slug = ?
        """,
        (ms, mds),
    ).fetchall()
    out = [(r[0], r[1]) for r in ciftler]
    if not out:
        kat = conn.execute(
            """
            SELECT make_slug, model_slug, aliases
            FROM arac_katalogu
            WHERE make_slug = ? AND (model_slug = ? OR LOWER(COALESCE(aliases,'')) LIKE ?)
            """,
            (ms, mds, f"%{model.lower()}%"),
        ).fetchall()
        for r in kat:
            out.append((r[0], r[1]))
    return out


def komut_arac(conn: sqlite3.Connection, args: argparse.Namespace) -> int:
    kosullar: list[str] = []
    param: list[Any] = []

    alias_ciftleri = _eslesen_aliaslar(conn, args.marka, args.model)
    if alias_ciftleri:
        alt_kosul = ["(make_slug = ? AND model_slug = ?)"] * (1 + len(alias_ciftleri))
        kosullar.append("(" + " OR ".join(alt_kosul) + ")")
        param.extend([slugify(args.marka), slugify(args.model)])
        for amk, amd in alias_ciftleri:
            param.extend([amk, amd])
    else:
        if args.marka:
            ms = slugify(args.marka)
            kosullar.append("(make_slug = ? OR LOWER(make) LIKE ?)")
            param.extend([ms, f"%{args.marka.lower()}%"])
        if args.model:
            mds = slugify(args.model)
            kosullar.append("(model_slug = ? OR LOWER(model) LIKE ?)")
            param.extend([mds, f"%{args.model.lower()}%"])
    if args.nesil:
        kosullar.append("LOWER(generation) LIKE ?")
        param.append(f"%{args.nesil.lower()}%")
    if args.yil:
        kosullar.append("(gen_year_start IS NULL OR gen_year_start <= ?) AND (gen_year_end IS NULL OR gen_year_end >= ?)")
        param.extend([args.yil, args.yil])
    if args.yakit:
        kosullar.append("projectalpha_yakit = ?")
        param.append(slugify(args.yakit))
    if args.motor:
        kosullar.append("(LOWER(engine_label) LIKE ? OR LOWER(COALESCE(specs_json, '')) LIKE ?)")
        lik = f"%{args.motor.lower()}%"
        param.extend([lik, lik])

    where = f"WHERE {' AND '.join(kosullar)}" if kosullar else ""
    sorgu = f"""
        SELECT id, make_group, make, make_slug, model, model_slug, generation,
               gen_year_start, gen_year_end, body_type, projectalpha_govde,
               engine_label, fuel_type, projectalpha_yakit, cylinders,
               displacement_cc, power_hp, torque_nm, transmission,
               projectalpha_sanziman, drivetrain, zero_to_hundred_s,
               top_speed_kmh, tire_size, fuel_capacity_l, gearbox_raw,
               front_brakes, rear_brakes, unladen_weight_kg, wltp_combined
        FROM arac_motorlari
        {where}
        ORDER BY make, model, COALESCE(gen_year_start, 0) DESC, generation, id
        LIMIT ?
    """
    param.append(args.limit)
    satirlar = [dict(r) for r in conn.execute(sorgu, param)]

    if args.json:
        print(json.dumps(satirlar, ensure_ascii=False, indent=2))
        return 0
    if args.yaml:
        arac_yaml_yaz(satirlar)
        return 0

    if not satirlar:
        print("Eşleşen araç/motor kaydı bulunamadı.")
        return 0

    print(f"Bulunan kayıt sayısı: {len(satirlar)} (limit: {args.limit})")
    for r in satirlar:
        yillar = f"{r['gen_year_start'] or '?'}-{r['gen_year_end'] or 'devam'}"
        print(f"- [{r['id']}] {r['make']} {r['model']} | {r['generation']} ({yillar}) | govde={r['projectalpha_govde'] or '-'}")
        detay = [
            f"motor: {r['engine_label']}",
            f"yakit={r['projectalpha_yakit']}",
            f"hp={r['power_hp'] or '-'}",
            f"tork={r['torque_nm'] or '-'} Nm",
            f"sanziman={r['projectalpha_sanziman'] or '-'}",
        ]
        if r.get("tire_size"):
            detay.append(f"lastik={r['tire_size']}")
        if r.get("fuel_capacity_l"):
            detay.append(f"depo={r['fuel_capacity_l']:g} L")
        print("  " + " | ".join(detay))
    return 0


def obd_yaml_yaz(r: dict[str, Any]) -> None:
    causes = json.loads(r.get("common_causes_json") or "[]")
    symptoms = json.loads(r.get("symptoms_json") or "[]")
    comps = json.loads(r.get("affected_components_json") or "[]")
    sources = json.loads(r.get("sources_json") or "[]")

    code = r["code"]
    slug = f"{code.lower()}-{slugify(r['title_en'])[:42]}".strip("-")
    kendin_yap = bool(r["projectalpha_kendin_yap"])
    if r["projectalpha_zorluk"] == 3:
        kendin_yap = False
    ilk_kaynak = sources[0] if sources else "https://github.com/foerbsnavi/OBDex"

    print(f"# content/belirtiler/{slug}.yaml taslağı (kaynak: foerbsnavi/OBDex CC0-1.0)")
    print(f"slug: {slug}")
    print("durum: taslak")
    print(f"kategori: {r['projectalpha_kategori']}")
    print(f"baslik: {yaml_str(code + ' - [TÜRKÇE BAŞLIK YAZIN: ' + r['title_en'] + ']')}")
    print("kaynaklar:")
    for s in (sources or [ilk_kaynak]):
        print(f"  - {yaml_str(s)}")
    bilesen_ozeti = ", ".join(comps[:5])
    inceleme = f"OBDex ({code}): {r['title_en']} | Zorluk={r['projectalpha_zorluk']} | KendinYap={kendin_yap} | Bilesenler={bilesen_ozeti}"
    print(f"inceleme_notu: {yaml_str(inceleme)}")
    print("akis:")
    print(f"  soru: {yaml_str('[TÜRKÇELEŞTİRİN] Araçta şu belirtilerden hangisi görülüyor? (' + ('; '.join(symptoms[:2]) or r['title_en']) + ')')}")
    print("  cevaplar:")
    if not kendin_yap:
        print("    - etiket: \"Evet, belirti mevcut\"")
        print(f"      kontrol: {yaml_str('[TÜRKÇELEŞTİRİN / GÜVENLİK SINIRI] Bu arıza güvenlik veya karmaşık sistemlerle (' + (', '.join(comps[:3]) or code) + ') ilgili olduğundan müdahale etmeyin; yetkili/uzman ustaya kontrol ettirin.')}")
        print("      ustaya_git: true")
    else:
        for idx, c in enumerate(causes[:2], start=1):
            lbl = c.get("label") or f"Cause {idx}"
            print(f"    - etiket: {yaml_str('[TÜRKÇE SEÇENEK ' + str(idx) + '] ' + lbl[:70])}")
            print(f"      kontrol: {yaml_str('[TÜRKÇELEŞTİRİN] Güvenli görsel kontrol sonrası sorun sürerse ustaya başvurun.')}")
            print("      ustaya_git: true")
    print("ustaya_soyle:")
    print(f"  - etiket: {yaml_str('Arıza kodu / belirti')}")
    print(f"    ipucu: {yaml_str(code + ' — ' + r['title_en'])}")
    print("  - etiket: \"Ne zaman başladı?\"")
    print("    ipucu: \"Soğukta mı sıcakta mı, hızlanırken mi rölantide mi?\"")


def komut_obd(conn: sqlite3.Connection, args: argparse.Namespace) -> int:
    q = (args.sorgu or "").strip()
    kosullar: list[str] = []
    param: list[Any] = []

    tam_kod = bool(re.match(r"^[PBCUpbcu][0-3][0-9A-Fa-f]{3}$", q))
    if q:
        if tam_kod:
            kosullar.append("code = ?")
            param.append(q.upper())
        else:
            lik = f"%{q.lower()}%"
            kosullar.append(
                "(LOWER(code) LIKE ? OR LOWER(title_en) LIKE ? OR LOWER(COALESCE(description_en,'')) LIKE ? "
                "OR LOWER(COALESCE(symptoms_json,'')) LIKE ? OR LOWER(COALESCE(common_causes_json,'')) LIKE ? "
                "OR LOWER(COALESCE(affected_components_json,'')) LIKE ?)"
            )
            param.extend([lik, lik, lik, lik, lik, lik])

    if args.kategori:
        kosullar.append("(category = ? OR projectalpha_kategori = ?)")
        param.extend([args.kategori, args.kategori])
    if args.kendin_yap:
        kosullar.append("projectalpha_kendin_yap = 1")

    where = f"WHERE {' AND '.join(kosullar)}" if kosullar else ""
    sorgu = f"SELECT * FROM obd_kodlari {where} ORDER BY code LIMIT ?"
    param.append(args.limit)
    satirlar = [dict(r) for r in conn.execute(sorgu, param)]

    if args.json:
        for r in satirlar:
            for k in ("affected_components_json", "common_causes_json", "symptoms_json", "related_codes_json", "applies_to_json", "sources_json"):
                r[k[:-5]] = json.loads(r.pop(k) or "[]")
        print(json.dumps(satirlar, ensure_ascii=False, indent=2))
        return 0

    if args.yaml:
        if not satirlar:
            print("# Eşleşen OBD-II kodu bulunamadı.")
            return 0
        obd_yaml_yaz(satirlar[0])
        return 0

    if not satirlar:
        print("Eşleşen OBD-II arıza kodu bulunamadı.")
        return 0

    print(f"Bulunan OBD-II kodu: {len(satirlar)}")
    for r in satirlar:
        causes = json.loads(r.get("common_causes_json") or "[]")
        symptoms = json.loads(r.get("symptoms_json") or "[]")
        sources = json.loads(r.get("sources_json") or "[]")
        diy_txt = "kendin_yap: true" if r["projectalpha_kendin_yap"] else "kendin_yap: false (ustaya birak)"
        print(f"- {r['code']} [{r['projectalpha_kategori']} | zorluk={r['projectalpha_zorluk']} | {diy_txt}] — {r['title_en']}")
        if symptoms:
            print("  Belirtiler: " + "; ".join(symptoms[:3]))
        if causes:
            print("  Olası nedenler: " + "; ".join(f"{c.get('label')} ({c.get('likelihood')})" for c in causes[:3]))
        if sources:
            print(f"  Kaynak: {sources[0]}")
    return 0


def komut_filtre(conn: sqlite3.Connection, args: argparse.Namespace) -> int:
    kosullar: list[str] = []
    param: list[Any] = []

    if args.marka:
        ms = slugify(args.marka)
        kosullar.append("(make_slug = ? OR LOWER(make) LIKE ?)")
        param.extend([ms, f"%{args.marka.lower()}%"])
    if args.model:
        mds = slugify(args.model)
        kosullar.append("(model_slug = ? OR LOWER(model) LIKE ?)")
        param.extend([mds, f"%{args.model.lower()}%"])
    if args.yil:
        kosullar.append("year = ?")
        param.append(args.yil)
    if args.motor:
        lik = f"%{args.motor.lower()}%"
        kosullar.append("(LOWER(COALESCE(engine,'')) LIKE ? OR LOWER(COALESCE(engine_code,'')) LIKE ?)")
        param.extend([lik, lik])

    where = f"WHERE {' AND '.join(kosullar)}" if kosullar else ""
    sorgu = f"SELECT * FROM yag_filtreleri {where} ORDER BY make, model, year DESC, engine LIMIT ?"
    param.append(args.limit)
    satirlar = [dict(r) for r in conn.execute(sorgu, param)]

    if args.json:
        print(json.dumps(satirlar, ensure_ascii=False, indent=2))
        return 0

    if not satirlar:
        print("Eşleşen yağ filtresi kaydı bulunamadı.")
        return 0

    print(f"Bulunan filtre eşleşmesi: {len(satirlar)}")
    for r in satirlar:
        parcalar = [
            f"{k}={r[k]}"
            for k in ("wix", "wix_xp", "mobil1", "kn", "microgard")
            if r.get(k)
        ]
        kod = f" [{r['engine_code']}]" if r.get("engine_code") else ""
        print(f"- {r['year'] or '?'} {r['make']} {r['model']} | {r['engine'] or '-'}{kod}")
        print("  Filtreler: " + (", ".join(parcalar) if parcalar else "-"))
    return 0


def komut_ilk100(conn: sqlite3.Connection, args: argparse.Namespace) -> int:
    kosullar: list[str] = []
    param: list[Any] = []
    if args.marka:
        ms = slugify(args.marka)
        kosullar.append("(marka_slug = ? OR LOWER(marka_ad) LIKE ?)")
        param.extend([ms, f"%{args.marka.lower()}%"])
    if args.sinif:
        kosullar.append("LOWER(sinif) LIKE ?")
        param.append(f"%{args.sinif.lower()}%")

    where = f"WHERE {' AND '.join(kosullar)}" if kosullar else ""
    satirlar = [
        dict(r)
        for r in conn.execute(
            f"SELECT * FROM turkiye_ilk100 {where} ORDER BY sira LIMIT ?",
            [*param, args.limit],
        )
    ]
    if args.json:
        print(json.dumps(satirlar, ensure_ascii=False, indent=2))
        return 0
    print(f"Türkiye İlk 100 Araç Kataloğu ({len(satirlar)} model):")
    for r in satirlar:
        ev = f" | ev={r['ev_marka_slug']}/{r['ev_model_slug']}" if r.get("ev_model_slug") else ""
        alias = f" -> gor3a:{r['gor3a_marka_slug']}/{r['gor3a_model_slug']}" if (
            r["gor3a_marka_slug"] != r["marka_slug"] or r["gor3a_model_slug"] != r["model_slug"]
        ) else ""
        print(f"  {r['sira']:>3}. {r['marka_ad']} {r['model_ad']} ({r['marka_slug']}/{r['model_slug']}) [{r['sinif']}]{alias}{ev}")
    return 0


def komut_ev(conn: sqlite3.Connection, args: argparse.Namespace) -> int:
    kosullar: list[str] = []
    param: list[Any] = []
    if args.marka:
        ms = slugify(args.marka)
        kosullar.append("(make_slug = ? OR LOWER(make_name) LIKE ?)")
        param.extend([ms, f"%{args.marka.lower()}%"])
    if args.model:
        lik = f"%{args.model.lower().replace('-', '_')}%"
        kosullar.append("(model_slug LIKE ? OR LOWER(model_name) LIKE ?)")
        param.extend([lik, f"%{args.model.lower()}%"])
    if args.yil:
        kosullar.append("year = ?")
        param.append(args.yil)

    where = f"WHERE {' AND '.join(kosullar)}" if kosullar else ""
    satirlar = [
        dict(r)
        for r in conn.execute(
            f"SELECT * FROM elektrikli_araclar {where} ORDER BY make_name, model_name, year DESC, id LIMIT ?",
            [*param, args.limit],
        )
    ]
    if args.json:
        for r in satirlar:
            r["sources"] = json.loads(r.pop("sources_json") or "[]")
        print(json.dumps(satirlar, ensure_ascii=False, indent=2))
        return 0
    if not satirlar:
        print("Eşleşen elektrikli araç bulunamadı.")
        return 0
    print(f"Bulunan EV varyantı: {len(satirlar)}")
    for r in satirlar:
        print(
            f"- {r['year'] or '?'} {r['make_name']} {r['model_name']} | {r['trim_name'] or '-'} "
            f"| {r['power_hp'] or '-'} hp ({r['torque_nm'] or '-'} Nm)"
        )
        print(
            f"  batarya={r['battery_net_kwh'] or r['battery_gross_kwh'] or '-'} kWh | "
            f"AC={r['ac_max_kw'] or '-'} kW | DC={r['dc_max_kw'] or '-'} kW | "
            f"WLTP={r['wltp_range_km'] or '-'} km | soket={r['charge_port'] or '-'}"
        )
    return 0


def komut_modeller(conn: sqlite3.Connection, args: argparse.Namespace) -> int:
    kosullar: list[str] = []
    param: list[Any] = []
    if args.marka:
        ms = slugify(args.marka)
        kosullar.append("(marka_slug = ? OR LOWER(marka_ad) LIKE ?)")
        param.extend([ms, f"%{args.marka.lower()}%"])

    where = f"WHERE {' AND '.join(kosullar)}" if kosullar else ""
    satirlar = [
        dict(r)
        for r in conn.execute(
            f"SELECT * FROM marka_model_katalogu {where} ORDER BY id LIMIT ?",
            [*param, args.limit],
        )
    ]
    if args.json:
        print(json.dumps(satirlar, ensure_ascii=False, indent=2))
        return 0
    if not satirlar:
        print("Eşleşen marka/model bulunamadı.")
        return 0

    markalar_ozet: dict[str, list[dict[str, Any]]] = {}
    for r in satirlar:
        markalar_ozet.setdefault(f"{r['marka_ad']} ({r['marka_slug']})", []).append(r)

    print(f"Kanonik Marka/Model Kataloğu: {len(markalar_ozet)} marka, {len(satirlar)} model")
    for marka_baslik, modeller in markalar_ozet.items():
        print(f"\n{marka_baslik} [{len(modeller)} model]:")
        for r in modeller:
            yillar = f"{r['yil_baslangic'] or '?'}-{r['yil_bitis'] or 'devam'}"
            print(
                f"  - {r['model_ad']} ({r['model_slug']}) | {yillar} | "
                f"{r['nesil_sayisi']} nesil, {r['motor_sayisi']} motor [{r['govdeler']}]"
            )
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="projectalpha açık kaynak otomotiv referans veritabanı sorgu aracı")
    sub = parser.add_subparsers(dest="komut", required=True)

    p_ozet = sub.add_parser("ozet", help="Veritabanı özetini ve lisans bilgilerini gösterir")
    p_ozet.add_argument("--json", action="store_true")

    p_arac = sub.add_parser("arac", help="Araç, nesil ve motor teknik verilerini arar")
    p_arac.add_argument("--marka", help="Marka adı veya slug (ör. renault)")
    p_arac.add_argument("--model", help="Model adı veya slug (ör. clio)")
    p_arac.add_argument("--nesil", help="Nesil içinde geçen metin")
    p_arac.add_argument("--yil", type=int, help="Üretim yılı filtresi")
    p_arac.add_argument("--yakit", help="benzin|dizel|hibrit|elektrik|lpg")
    p_arac.add_argument("--motor", help="Motor etiketi veya specs JSON içinde arama")
    p_arac.add_argument("--limit", type=int, default=20)
    p_arac.add_argument("--json", action="store_true")
    p_arac.add_argument("--yaml", action="store_true", help="projectalpha content/araclar.yaml taslağı basar")

    p_obd = sub.add_parser("obd", help="OBD-II arıza kodu veya belirti/neden arar")
    p_obd.add_argument("sorgu", nargs="?", default="", help="Kod (ör. P0420) veya İngilizce anahtar kelime")
    p_obd.add_argument("--kategori", help="OBDex veya projectalpha kategori kodu")
    p_obd.add_argument("--kendin-yap", action="store_true", help="Yalnızca kendin_yap uygun kodları getir")
    p_obd.add_argument("--limit", type=int, default=10)
    p_obd.add_argument("--json", action="store_true")
    p_obd.add_argument("--yaml", action="store_true", help="projectalpha content/belirtiler/<slug>.yaml iskeleti basar")

    p_filtre = sub.add_parser("filtre", help="Yağ filtresi eşdeğer parça numaralarını arar")
    p_filtre.add_argument("--marka")
    p_filtre.add_argument("--model")
    p_filtre.add_argument("--yil", type=int)
    p_filtre.add_argument("--motor")
    p_filtre.add_argument("--limit", type=int, default=20)
    p_filtre.add_argument("--json", action="store_true")

    p_ilk100 = sub.add_parser("ilk100", help="Türkiye en çok satılan ilk 100 araç kataloğunu listeler")
    p_ilk100.add_argument("--marka")
    p_ilk100.add_argument("--sinif", help="B-Hatchback, C-SUV, Hafif Ticari vb.")
    p_ilk100.add_argument("--limit", type=int, default=100)
    p_ilk100.add_argument("--json", action="store_true")

    p_ev = sub.add_parser("ev", help="Elektrikli araç batarya, şarj ve menzil verilerini arar")
    p_ev.add_argument("--marka")
    p_ev.add_argument("--model")
    p_ev.add_argument("--yil", type=int)
    p_ev.add_argument("--limit", type=int, default=20)
    p_ev.add_argument("--json", action="store_true")

    p_modeller = sub.add_parser("modeller", help="Markalara göre kanonik tüm model listesini gösterir")
    p_modeller.add_argument("--marka", help="Marka adı veya slug (ör. mercedes-benz)")
    p_modeller.add_argument("--limit", type=int, default=1000)
    p_modeller.add_argument("--json", action="store_true")

    args = parser.parse_args()
    conn = baglan()
    try:
        if args.komut == "ozet":
            return komut_ozet(conn, args.json)
        if args.komut == "arac":
            return komut_arac(conn, args)
        if args.komut == "obd":
            return komut_obd(conn, args)
        if args.komut == "filtre":
            return komut_filtre(conn, args)
        if args.komut == "ilk100":
            return komut_ilk100(conn, args)
        if args.komut == "ev":
            return komut_ev(conn, args)
        if args.komut == "modeller":
            return komut_modeller(conn, args)
        return 1
    finally:
        conn.close()


if __name__ == "__main__":
    raise SystemExit(main())
