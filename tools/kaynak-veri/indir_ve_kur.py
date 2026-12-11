#!/usr/bin/env python3
"""Açık kaynak otomotiv veri kümelerini indirir ve tek bir SQLite referans veritabanına derler.

Kullanım:
  python tools/kaynak-veri/indir_ve_kur.py                # İndir + derle
  python tools/kaynak-veri/indir_ve_kur.py --yalniz-indir # Yalnızca ham dosyaları .cache/ içine indir
  python tools/kaynak-veri/indir_ve_kur.py --yalniz-derle # .cache/ içinden otomotiv_kaynak.sqlite üret
"""

from __future__ import annotations

import argparse
import csv
import io
import json
import re
import sqlite3
import sys
import unicodedata
import urllib.error
import urllib.request
import zipfile
from pathlib import Path
from typing import Any

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

KOK_DIZIN = Path(__file__).resolve().parent
CACHE_DIZIN = KOK_DIZIN / ".cache"
DB_YOLU = KOK_DIZIN / "otomotiv_kaynak.sqlite"

GOR3A_SURUM = "v1.0.3"
GOR3A_ZIP_URL = f"https://github.com/gor3a/vehicle-makes-models/releases/download/{GOR3A_SURUM}/vehicle-data-json.zip"
GOR3A_LISANS_URL = f"https://raw.githubusercontent.com/gor3a/vehicle-makes-models/{GOR3A_SURUM}/LICENSE-DATA"

OBDEX_TABAN = "https://raw.githubusercontent.com/foerbsnavi/OBDex/HEAD/data"
OBDEX_DTC_DOSYALAR = [
    "generic/B0xxx_enriched.yaml",
    "generic/C0xxx_enriched.yaml",
    "generic/P0xxx_enriched.yaml",
    "generic/P2xxx_enriched.yaml",
    "generic/P3xxx_enriched.yaml",
    "generic/U0xxx_enriched.yaml",
    "generic/U3xxx_enriched.yaml",
]
OBDEX_PID_DOSYALAR = [
    "pids/mode01.yaml",
    "pids/mode09.yaml",
]

OILSPEC_TABAN = "https://raw.githubusercontent.com/carbonautorepair/oilspec-commons/HEAD/data"
OILSPEC_DOSYALAR = [
    "oil_filters.csv",
    "filter_sets.csv",
]

VEHICLESDB_SURUM = "v2026.12.2"
VEHICLESDB_CSV_URL = f"https://github.com/vehiclesdb/vehiclesdb/releases/download/{VEHICLESDB_SURUM}/vehicles.csv"
VEHICLESDB_ATIF_URL = f"https://github.com/vehiclesdb/vehiclesdb/releases/download/{VEHICLESDB_SURUM}/ATTRIBUTION.md"

OPENEV_SURUM = "v1.24.0"
OPENEV_JSON_URL = f"https://github.com/open-ev-data/open-ev-data-dataset/releases/download/{OPENEV_SURUM}/open-ev-data-{OPENEV_SURUM}.json"

TURKIYE_MARKALARI = {
    "renault",
    "fiat",
    "toyota",
    "volkswagen",
    "hyundai",
    "ford",
    "peugeot",
    "citroen",
    "opel",
    "dacia",
    "honda",
    "skoda",
    "seat",
    "cupra",
    "kia",
    "nissan",
    "mercedes-benz",
    "bmw",
    "audi",
    "volvo",
    "suzuki",
    "chery",
    "mg",
    "alfa-romeo",
    "jeep",
    "mitsubishi",
    "mazda",
    "subaru",
    "mini",
    "land-rover",
    "togg",
    "byd",
    "tesla",
    "volvo",
    "chevrolet",
    "mazda",
    "mitsubishi",
    "ds",
    "porsche",
    "lexus",
    "kgm",
    "ssangyong",
    "jaguar",
    "smart",
    "isuzu",
    "iveco",
    "maserati",
    "daihatsu",
    "jaecoo",
    "skywell",
    "leapmotor",
}

# Sadeleştirmede tutulacak en eski nesil bitiş yılı (bu yıldan önce biten nesiller atılır).
EN_ESKI_YIL = 1996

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


def indir(url: str, hedef: Path, zorunlu: bool = True) -> bool:
    hedef.parent.mkdir(parents=True, exist_ok=True)
    if hedef.exists() and hedef.stat().st_size > 0:
        print(f"  [önbellek] {hedef.name} ({hedef.stat().st_size:,} bayt)")
        return True
    print(f"  [indir] {url}")
    req = urllib.request.Request(url, headers={"User-Agent": "projectalpha-kaynak-veri/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            veri = resp.read()
        hedef.write_bytes(veri)
        print(f"  [tamam] {hedef.name} ({len(veri):,} bayt)")
        return True
    except urllib.error.HTTPError as e:
        if not zorunlu:
            print(f"  [uyarı] isteğe bağlı dosya alınamadı ({e.code}): {url}")
            return False
        raise


def tum_dosyalari_indir() -> None:
    print("1/3 gor3a/vehicle-makes-models indiriliyor...")
    indir(GOR3A_ZIP_URL, CACHE_DIZIN / "vehicle-data-json.zip", zorunlu=True)
    indir(GOR3A_LISANS_URL, CACHE_DIZIN / "GOR3A_LICENSE_DATA.txt", zorunlu=False)

    print("2/3 foerbsnavi/OBDex indiriliyor...")
    for rel in OBDEX_DTC_DOSYALAR + OBDEX_PID_DOSYALAR:
        indir(f"{OBDEX_TABAN}/{rel}", CACHE_DIZIN / "obdex" / Path(rel).name, zorunlu=True)

    print("3/5 carbonautorepair/oilspec-commons indiriliyor...")
    for ad in OILSPEC_DOSYALAR:
        indir(f"{OILSPEC_TABAN}/{ad}", CACHE_DIZIN / "oilspec" / ad, zorunlu=True)

    print("4/5 vehiclesdb indiriliyor...")
    indir(VEHICLESDB_CSV_URL, CACHE_DIZIN / "vehiclesdb" / "vehicles.csv", zorunlu=True)
    indir(VEHICLESDB_ATIF_URL, CACHE_DIZIN / "vehiclesdb" / "ATTRIBUTION.md", zorunlu=False)

    print("5/5 open-ev-data indiriliyor...")
    indir(OPENEV_JSON_URL, CACHE_DIZIN / "openev" / f"open-ev-data-{OPENEV_SURUM}.json", zorunlu=True)


def govde_esle(generation: str | None, body_type: str | None) -> str | None:
    metin = f"{generation or ''} {body_type or ''}".lower()
    if any(k in metin for k in ("estate", "wagon", "tourer", "sport tourer", "break", "variant", "sw", "combi")):
        return "sw"
    if any(k in metin for k in ("hatchback", "5 doors", "3 doors", "5-door", "3-door", "compact")):
        return "hatchback"
    if any(k in metin for k in ("suv", "crossover", "4x4", "off-road", "sav")):
        return "suv"
    if any(k in metin for k in ("sedan", "saloon", "berline", "notchback", "4 doors")):
        return "sedan"
    return None


def yakit_esle(fuel_type: str | None, engine_label: str | None) -> str:
    f = f"{fuel_type or ''} {engine_label or ''}".lower()
    if "electric" in f and "hybrid" not in f:
        return "elektrik"
    if "hybrid" in f or "phev" in f or "mhev" in f or "e-tech" in f:
        return "hibrit"
    if "diesel" in f or "dci" in f or "multijet" in f or "tdi" in f or "hdi" in f or "cdti" in f:
        return "dizel"
    if "lpg" in f or "autogas" in f or "bifuel" in f:
        return "lpg"
    return "benzin"


def sanziman_esle(transmission: str | None, engine_label: str | None, gearbox_raw: str | None) -> str | None:
    s = f"{transmission or ''} {engine_label or ''} {gearbox_raw or ''}".lower()
    if "edc" in s:
        return "edc"
    if "cvt" in s or "e-cvt" in s:
        return "cvt"
    if any(k in s for k in ("automatic", "dsg", "dct", "tiptronic", "eat", "s-tronic", "7g", "8g", "9g", "at")):
        return "otomatik"
    if any(k in s for k in ("manual", "mt", "5-speed", "6-speed")):
        return "manuel"
    return None


def ilk_float(metin: Any) -> float | None:
    if metin is None:
        return None
    if isinstance(metin, (int, float)):
        return float(metin)
    m = re.search(r"(\d+(?:[.,]\d+)?)", str(metin))
    if not m:
        return None
    try:
        return float(m.group(1).replace(",", "."))
    except ValueError:
        return None


def yakit_deposu_l(specs: dict[str, Any]) -> float | None:
    val = specs.get("ENGINE SPECS / Fuel capacity")
    if not val:
        return None
    s = str(val)
    # "11.9 gal (45.0 L)" ya da "50 L" biçimlerini destekle
    m_l = re.search(r"(\d+(?:[.,]\d+)?)\s*(?:l|lt|liter|litre)\b", s, flags=re.IGNORECASE)
    if m_l:
        return float(m_l.group(1).replace(",", "."))
    return ilk_float(s)


def agirlik_kg(specs: dict[str, Any], raw_curb: Any) -> int | None:
    if isinstance(raw_curb, (int, float)):
        return int(round(raw_curb))
    val = specs.get("WEIGHT SPECS / Unladen Weight")
    if not val:
        return None
    m = re.search(r"(\d{3,4})\s*kg\b", str(val), flags=re.IGNORECASE)
    if m:
        return int(m.group(1))
    return None


def sema_olustur(conn: sqlite3.Connection) -> None:
    conn.executescript(
        """
        PRAGMA page_size = 8192;
        PRAGMA journal_mode = OFF;
        PRAGMA synchronous = OFF;
        PRAGMA temp_store = MEMORY;

        DROP TABLE IF EXISTS arac_motorlari;
        DROP TABLE IF EXISTS obd_kodlari;
        DROP TABLE IF EXISTS obd_pidleri;
        DROP TABLE IF EXISTS yag_filtreleri;
        DROP TABLE IF EXISTS filtre_setleri;
        DROP TABLE IF EXISTS arac_katalogu;
        DROP TABLE IF EXISTS elektrikli_araclar;
        DROP TABLE IF EXISTS turkiye_ilk100;
        DROP TABLE IF EXISTS marka_model_katalogu;
        DROP TABLE IF EXISTS veri_kaynaklari;

        CREATE TABLE arac_motorlari (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            make_group TEXT NOT NULL,
            make TEXT NOT NULL,
            make_slug TEXT NOT NULL,
            model TEXT NOT NULL,
            model_slug TEXT NOT NULL,
            generation TEXT NOT NULL,
            gen_year_start INTEGER,
            gen_year_end INTEGER,
            body_type TEXT,
            projectalpha_govde TEXT,
            engine_label TEXT NOT NULL,
            fuel_type TEXT,
            projectalpha_yakit TEXT NOT NULL,
            cylinders INTEGER,
            displacement_cc INTEGER,
            power_hp INTEGER,
            torque_nm INTEGER,
            transmission TEXT,
            projectalpha_sanziman TEXT,
            drivetrain TEXT,
            zero_to_hundred_s REAL,
            top_speed_kmh INTEGER,
            tire_size TEXT,
            fuel_capacity_l REAL,
            gearbox_raw TEXT,
            front_brakes TEXT,
            rear_brakes TEXT,
            cargo_volume_raw TEXT,
            unladen_weight_kg INTEGER,
            wltp_combined TEXT,
            specs_json TEXT
        );

        CREATE TABLE obd_kodlari (
            code TEXT PRIMARY KEY,
            category TEXT NOT NULL,
            projectalpha_kategori TEXT NOT NULL,
            title_en TEXT NOT NULL,
            description_en TEXT,
            difficulty TEXT,
            diy_possible INTEGER,
            projectalpha_zorluk INTEGER NOT NULL,
            projectalpha_kendin_yap INTEGER NOT NULL,
            projectalpha_sure_dk INTEGER NOT NULL,
            mil_light INTEGER,
            emissions_relevant INTEGER,
            limp_mode_possible INTEGER,
            affected_components_json TEXT,
            common_causes_json TEXT,
            symptoms_json TEXT,
            related_codes_json TEXT,
            applies_to_json TEXT,
            sources_json TEXT,
            reviewed TEXT
        );

        CREATE TABLE obd_pidleri (
            mode TEXT NOT NULL,
            pid TEXT NOT NULL,
            raw_json TEXT NOT NULL,
            PRIMARY KEY (mode, pid)
        );

        CREATE TABLE yag_filtreleri (
            vehicle_id INTEGER NOT NULL,
            year INTEGER,
            make TEXT NOT NULL,
            make_slug TEXT NOT NULL,
            model TEXT NOT NULL,
            model_slug TEXT NOT NULL,
            engine TEXT,
            engine_code TEXT,
            filter_set_id INTEGER,
            microgard TEXT,
            microgard_select TEXT,
            wix TEXT,
            wix_xp TEXT,
            mobil1 TEXT,
            kn TEXT
        );

        CREATE TABLE filtre_setleri (
            filter_set_id INTEGER PRIMARY KEY,
            microgard TEXT,
            microgard_select TEXT,
            wix TEXT,
            wix_xp TEXT,
            mobil1 TEXT,
            kn TEXT
        );

        CREATE TABLE arac_katalogu (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            kind TEXT NOT NULL,
            make_slug TEXT NOT NULL,
            make_name TEXT NOT NULL,
            model_slug TEXT NOT NULL,
            model_name TEXT NOT NULL,
            body_types TEXT,
            countries TEXT,
            regions TEXT,
            global_popularity_decile INTEGER,
            mass_popularity_decile INTEGER,
            aliases TEXT,
            year_start INTEGER,
            year_end INTEGER
        );

        CREATE TABLE elektrikli_araclar (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            make_slug TEXT NOT NULL,
            make_name TEXT NOT NULL,
            model_slug TEXT NOT NULL,
            model_name TEXT NOT NULL,
            year INTEGER,
            trim_name TEXT,
            power_kw REAL,
            power_hp INTEGER,
            torque_nm INTEGER,
            drivetrain TEXT,
            battery_chemistry TEXT,
            battery_gross_kwh REAL,
            battery_net_kwh REAL,
            heat_pump INTEGER,
            charge_port TEXT,
            ac_max_kw REAL,
            dc_max_kw REAL,
            wltp_range_km REAL,
            sources_json TEXT
        );

        CREATE TABLE turkiye_ilk100 (
            sira INTEGER PRIMARY KEY,
            marka_slug TEXT NOT NULL,
            marka_ad TEXT NOT NULL,
            model_slug TEXT NOT NULL,
            model_ad TEXT NOT NULL,
            sinif TEXT NOT NULL,
            gor3a_marka_slug TEXT NOT NULL,
            gor3a_model_slug TEXT NOT NULL,
            ev_marka_slug TEXT,
            ev_model_slug TEXT
        );

        CREATE TABLE marka_model_katalogu (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            marka_slug TEXT NOT NULL,
            marka_ad TEXT NOT NULL,
            model_slug TEXT NOT NULL,
            model_ad TEXT NOT NULL,
            yil_baslangic INTEGER,
            yil_bitis INTEGER,
            nesil_sayisi INTEGER NOT NULL,
            motor_sayisi INTEGER NOT NULL,
            govdeler TEXT,
            kaynak TEXT
        );

        CREATE TABLE veri_kaynaklari (
            id TEXT PRIMARY KEY,
            ad TEXT NOT NULL,
            repo_url TEXT NOT NULL,
            surum TEXT NOT NULL,
            lisans TEXT NOT NULL,
            ticari_uygun INTEGER NOT NULL,
            atif_gerekli INTEGER NOT NULL,
            kaynak_notu TEXT NOT NULL,
            kayit_sayisi INTEGER NOT NULL
        );
        """
    )


def derle_gor3a(conn: sqlite3.Connection) -> int:
    zip_yolu = CACHE_DIZIN / "vehicle-data-json.zip"
    if not zip_yolu.exists():
        raise FileNotFoundError(f"Bulunamadı: {zip_yolu}")

    satirlar: list[tuple[Any, ...]] = []
    with zipfile.ZipFile(zip_yolu, "r") as zf:
        json_dosyalari = sorted(
            n for n in zf.namelist()
            if n.startswith("json/") and n.endswith(".json") and not n.endswith("/all.json")
        )
        for dosya in json_dosyalari:
            veri = json.loads(zf.read(dosya))
            make_group = veri.get("group") or Path(dosya).stem
            for mk in veri.get("makes", []):
                make_name = mk.get("name") or make_group
                make_s = slugify(make_name)
                for md in mk.get("models", []):
                    model_name = md.get("name") or ""
                    model_s = slugify(model_name)
                    for gn in md.get("generations", []):
                        gen_name = gn.get("name") or ""
                        ys = gn.get("yearStart")
                        ye = gn.get("yearEnd")
                        bt = gn.get("bodyType")
                        p_govde = govde_esle(gen_name, bt)
                        for eng in gn.get("engines", []):
                            specs = eng.get("specs") or {}
                            gearbox_raw = specs.get("TRANSMISSION SPECS / Gearbox")
                            label = eng.get("label") or ""
                            fuel = eng.get("fuelType")
                            trans = eng.get("transmission")
                            satirlar.append((
                                make_group,
                                make_name,
                                make_s,
                                model_name,
                                model_s,
                                gen_name,
                                ys,
                                ye,
                                bt,
                                p_govde,
                                label,
                                fuel,
                                yakit_esle(fuel, label),
                                eng.get("cylinders"),
                                eng.get("displacementCc"),
                                eng.get("powerHp"),
                                eng.get("torqueNm"),
                                trans,
                                sanziman_esle(trans, label, gearbox_raw),
                                eng.get("drivetrain"),
                                eng.get("zeroToHundredKmhS"),
                                eng.get("topSpeedKmh"),
                                specs.get("TIRES SPECS / Tire Size"),
                                yakit_deposu_l(specs),
                                gearbox_raw,
                                specs.get("BRAKES SPECS / Front"),
                                specs.get("BRAKES SPECS / Rear"),
                                specs.get("DIMENSIONS / Cargo Volume"),
                                agirlik_kg(specs, eng.get("curbWeightKg")),
                                specs.get("FUEL ECONOMY (WLTP) / Combined") or specs.get("FUEL ECONOMY (NEDC) / Combined"),
                                None,
                            ))

    conn.executemany(
        """
        INSERT INTO arac_motorlari (
            make_group, make, make_slug, model, model_slug, generation,
            gen_year_start, gen_year_end, body_type, projectalpha_govde,
            engine_label, fuel_type, projectalpha_yakit, cylinders,
            displacement_cc, power_hp, torque_nm, transmission,
            projectalpha_sanziman, drivetrain, zero_to_hundred_s,
            top_speed_kmh, tire_size, fuel_capacity_l, gearbox_raw,
            front_brakes, rear_brakes, cargo_volume_raw, unladen_weight_kg,
            wltp_combined, specs_json
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        satirlar,
    )
    return len(satirlar)


def obd_kategori_esle(cat: str | None) -> str:
    return {
        "powertrain": "tamir-motor",
        "chassis": "tamir-yuruyen",
        "body": "tamir-ic-aksam",
        "network": "tamir-ariza-tespiti",
    }.get(cat or "", "tamir-ariza-tespiti")


RISKI_BILESENLER = ("airbag", "srs", "restraint", "pretensioner", "brake", "abs", "fuel_rail", "fuel_line", "high_voltage", "hv_")


def obd_guvenlik_esle(entry: dict[str, Any]) -> tuple[int, int, int]:
    repair = entry.get("repair") or {}
    diff = (repair.get("difficulty") or "").lower()
    diy = repair.get("diy_possible")
    comps = " ".join(entry.get("affected_components") or []).lower()
    riskli_bilesen = any(k in comps for k in RISKI_BILESENLER)

    if diff in ("hard", "shop_only") or riskli_bilesen or diy is False:
        zorluk = 3
    elif diff == "medium":
        zorluk = 2
    else:
        zorluk = 1

    # projectalpha kontrol.dart kurali: zorluk == 3 -> kendin_yap kesinlikle 0 (false)
    kendin_yap = 0 if (zorluk == 3 or diy is False) else 1

    hours = repair.get("estimated_hours")
    if isinstance(hours, list) and len(hours) >= 1 and isinstance(hours[0], (int, float)):
        sure_dk = max(10, int(round(float(hours[0]) * 60)))
    else:
        sure_dk = 30 if zorluk == 1 else (60 if zorluk == 2 else 90)
    return zorluk, kendin_yap, sure_dk


def derle_obdex(conn: sqlite3.Connection) -> tuple[int, int]:
    import yaml

    loader = getattr(yaml, "CSafeLoader", yaml.SafeLoader)
    obdex_dir = CACHE_DIZIN / "obdex"

    dtc_satirlari: list[tuple[Any, ...]] = []
    for rel in OBDEX_DTC_DOSYALAR:
        dosya = obdex_dir / Path(rel).name
        if not dosya.exists():
            raise FileNotFoundError(f"Bulunamadı: {dosya}")
        veriler = yaml.load(dosya.read_text(encoding="utf-8"), Loader=loader) or []
        for entry in veriler:
            code = entry["code"]
            cat = entry.get("category") or "powertrain"
            repair = entry.get("repair") or {}
            flags = entry.get("flags") or {}
            zorluk, kendin_yap, sure_dk = obd_guvenlik_esle(entry)

            causes_en = [
                {
                    "id": c.get("id"),
                    "likelihood": c.get("likelihood"),
                    "label": (c.get("label") or {}).get("en"),
                }
                for c in (entry.get("common_causes") or [])
            ]
            symptoms_en = [
                (s.get("en") if isinstance(s, dict) else str(s))
                for s in (entry.get("symptoms") or [])
                if (not isinstance(s, dict) or s.get("en"))
            ]
            dtc_satirlari.append((
                code,
                cat,
                obd_kategori_esle(cat),
                (entry.get("title") or {}).get("en") or code,
                (entry.get("description") or {}).get("en"),
                repair.get("difficulty"),
                None if repair.get("diy_possible") is None else (1 if repair.get("diy_possible") else 0),
                zorluk,
                kendin_yap,
                sure_dk,
                None if flags.get("mil") is None else (1 if flags.get("mil") else 0),
                None if flags.get("emissions_relevant") is None else (1 if flags.get("emissions_relevant") else 0),
                None if flags.get("limp_mode_possible") is None else (1 if flags.get("limp_mode_possible") else 0),
                json.dumps(entry.get("affected_components") or [], ensure_ascii=False, separators=(",", ":")),
                json.dumps(causes_en, ensure_ascii=False, separators=(",", ":")),
                json.dumps(symptoms_en, ensure_ascii=False, separators=(",", ":")),
                json.dumps(entry.get("related_codes") or [], ensure_ascii=False, separators=(",", ":")),
                json.dumps(entry.get("applies_to") or {}, ensure_ascii=False, separators=(",", ":")),
                json.dumps(entry.get("sources") or [], ensure_ascii=False, separators=(",", ":")),
                entry.get("reviewed"),
            ))

    conn.executemany(
        """
        INSERT OR REPLACE INTO obd_kodlari (
            code, category, projectalpha_kategori, title_en, description_en,
            difficulty, diy_possible, projectalpha_zorluk, projectalpha_kendin_yap,
            projectalpha_sure_dk, mil_light, emissions_relevant, limp_mode_possible,
            affected_components_json, common_causes_json, symptoms_json,
            related_codes_json, applies_to_json, sources_json, reviewed
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        dtc_satirlari,
    )

    pid_satirlari: list[tuple[str, str, str]] = []
    for rel in OBDEX_PID_DOSYALAR:
        dosya = obdex_dir / Path(rel).name
        if not dosya.exists():
            raise FileNotFoundError(f"Bulunamadı: {dosya}")
        veriler = yaml.load(dosya.read_text(encoding="utf-8"), Loader=loader) or []
        for entry in veriler:
            mode = str(entry.get("mode") or "")
            pid = str(entry.get("pid") or "")
            if isinstance(entry.get("name"), dict):
                entry = {**entry, "name": {"en": entry["name"].get("en")}}
            pid_satirlari.append((mode, pid, json.dumps(entry, ensure_ascii=False, separators=(",", ":"))))

    conn.executemany(
        "INSERT OR REPLACE INTO obd_pidleri (mode, pid, raw_json) VALUES (?, ?, ?)",
        pid_satirlari,
    )
    return len(dtc_satirlari), len(pid_satirlari)


def _bos_none(v: str | None) -> str | None:
    if v is None:
        return None
    s = v.strip()
    return s if s else None


def derle_oilspec(conn: sqlite3.Connection) -> tuple[int, int]:
    oilspec_dir = CACHE_DIZIN / "oilspec"
    filtre_csv = oilspec_dir / "oil_filters.csv"
    set_csv = oilspec_dir / "filter_sets.csv"

    filtre_satirlari: list[tuple[Any, ...]] = []
    with filtre_csv.open("r", encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            filtre_satirlari.append((
                int(row["vehicle_id"]),
                int(row["year"]) if row.get("year") else None,
                row["make"].strip(),
                slugify(row["make"]),
                row["model"].strip(),
                slugify(row["model"]),
                _bos_none(row.get("engine")),
                _bos_none(row.get("engine_code")),
                int(row["filter_set_id"]) if row.get("filter_set_id") else None,
                _bos_none(row.get("microgard")),
                _bos_none(row.get("microgard_select")),
                _bos_none(row.get("wix")),
                _bos_none(row.get("wix_xp")),
                _bos_none(row.get("mobil1")),
                _bos_none(row.get("kn")),
            ))

    conn.executemany(
        """
        INSERT INTO yag_filtreleri (
            vehicle_id, year, make, make_slug, model, model_slug,
            engine, engine_code, filter_set_id, microgard, microgard_select,
            wix, wix_xp, mobil1, kn
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        filtre_satirlari,
    )

    set_satirlari: list[tuple[Any, ...]] = []
    with set_csv.open("r", encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            set_satirlari.append((
                int(row["filter_set_id"]),
                _bos_none(row.get("microgard")),
                _bos_none(row.get("microgard_select")),
                _bos_none(row.get("wix")),
                _bos_none(row.get("wix_xp")),
                _bos_none(row.get("mobil1")),
                _bos_none(row.get("kn")),
            ))

    conn.executemany(
        """
        INSERT OR REPLACE INTO filtre_setleri (
            filter_set_id, microgard, microgard_select, wix, wix_xp, mobil1, kn
        ) VALUES (?, ?, ?, ?, ?, ?, ?)
        """,
        set_satirlari,
    )
    return len(filtre_satirlari), len(set_satirlari)


def _int_none(v: str | None) -> int | None:
    if v is None:
        return None
    s = v.strip()
    if not s:
        return None
    try:
        return int(float(s))
    except ValueError:
        return None


def derle_vehiclesdb(conn: sqlite3.Connection) -> int:
    csv_yolu = CACHE_DIZIN / "vehiclesdb" / "vehicles.csv"
    if not csv_yolu.exists():
        raise FileNotFoundError(f"Bulunamadı: {csv_yolu}")

    satirlar: list[tuple[Any, ...]] = []
    with csv_yolu.open("r", encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            kind = (row.get("kind") or "").strip().lower()
            if kind not in ("car", "van"):
                continue
            satirlar.append((
                kind,
                slugify(row.get("make_slug") or row.get("make_name")),
                (row.get("make_name") or "").strip(),
                slugify(row.get("model_slug") or row.get("model_name")),
                (row.get("model_name") or "").strip(),
                _bos_none(row.get("body_types")),
                _bos_none(row.get("countries")),
                _bos_none(row.get("regions")),
                _int_none(row.get("global_popularity_decile")),
                _int_none(row.get("mass_popularity_decile")),
                _bos_none(row.get("aliases")),
                _int_none(row.get("year_start")),
                _int_none(row.get("year_end")),
            ))

    conn.executemany(
        """
        INSERT INTO arac_katalogu (
            kind, make_slug, make_name, model_slug, model_name, body_types,
            countries, regions, global_popularity_decile, mass_popularity_decile,
            aliases, year_start, year_end
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        satirlar,
    )
    return len(satirlar)


def derle_openev(conn: sqlite3.Connection) -> int:
    json_yolu = CACHE_DIZIN / "openev" / f"open-ev-data-{OPENEV_SURUM}.json"
    if not json_yolu.exists():
        raise FileNotFoundError(f"Bulunamadı: {json_yolu}")

    veri = json.loads(json_yolu.read_text(encoding="utf-8"))
    satirlar: list[tuple[Any, ...]] = []
    for v in veri.get("vehicles", []):
        mk = v.get("make") or {}
        md = v.get("model") or {}
        tr = v.get("trim") or {}
        pt = v.get("powertrain") or {}
        bat = v.get("battery") or {}
        chg = v.get("charging") or {}
        ac = chg.get("ac") or {}
        dc = chg.get("dc") or {}
        ports = [p.get("connector") for p in (v.get("charge_ports") or []) if p.get("connector")]
        wltp = None
        for r in (v.get("range") or {}).get("rated") or []:
            if r.get("cycle") == "wltp" and r.get("range_km"):
                wltp = float(r["range_km"])
                break
        if wltp is None:
            for r in (v.get("range") or {}).get("rated") or []:
                if r.get("range_km"):
                    wltp = float(r["range_km"])
                    break

        kw = pt.get("system_power_kw")
        hp = int(round(float(kw) * 1.35962)) if kw else None
        torque = int(round(float(pt["system_torque_nm"]))) if pt.get("system_torque_nm") else None
        heat_pump = bat.get("heat_pump")
        satirlar.append((
            slugify(mk.get("slug") or mk.get("name")),
            mk.get("name") or "",
            (md.get("slug") or "").strip().lower(),
            md.get("name") or "",
            v.get("year"),
            tr.get("name"),
            kw,
            hp,
            torque,
            pt.get("drivetrain"),
            bat.get("chemistry"),
            bat.get("pack_capacity_kwh_gross"),
            bat.get("pack_capacity_kwh_net"),
            None if heat_pump is None else (1 if heat_pump else 0),
            ",".join(sorted(set(ports))) if ports else None,
            ac.get("max_power_kw"),
            dc.get("max_power_kw"),
            wltp,
            json.dumps(v.get("sources") or [], ensure_ascii=False, separators=(",", ":")),
        ))

    conn.executemany(
        """
        INSERT INTO elektrikli_araclar (
            make_slug, make_name, model_slug, model_name, year, trim_name,
            power_kw, power_hp, torque_nm, drivetrain, battery_chemistry,
            battery_gross_kwh, battery_net_kwh, heat_pump, charge_port,
            ac_max_kw, dc_max_kw, wltp_range_km, sources_json
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        satirlar,
    )
    return len(satirlar)


def derle_turkiye_ilk100(conn: sqlite3.Connection) -> int:
    sys.path.insert(0, str(KOK_DIZIN))
    from turkiye_katalogu import TURKIYE_ILK_100

    satirlar = [
        (
            m["sira"],
            m["marka_slug"],
            m["marka_ad"],
            m["model_slug"],
            m["model_ad"],
            m["sinif"],
            m["gor3a_marka_slug"],
            m["gor3a_model_slug"],
            m["ev_marka_slug"],
            m["ev_model_slug"],
        )
        for m in TURKIYE_ILK_100
    ]
    conn.executemany(
        """
        INSERT INTO turkiye_ilk100 (
            sira, marka_slug, marka_ad, model_slug, model_ad, sinif,
            gor3a_marka_slug, gor3a_model_slug, ev_marka_slug, ev_model_slug
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        satirlar,
    )
    return len(satirlar)


def derle_marka_model_katalogu(conn: sqlite3.Connection) -> int:
    import yaml

    sys.path.insert(0, str(KOK_DIZIN))
    from kapsamli_katalog import kapsamli_agac_olustur

    araclar_yolu = KOK_DIZIN.parents[1] / "content" / "araclar.yaml"
    mevcut = yaml.safe_load(araclar_yolu.read_text(encoding="utf-8"))
    _, katalog = kapsamli_agac_olustur(mevcut)
    satirlar = [
        (
            k["marka_slug"],
            k["marka_ad"],
            k["model_slug"],
            k["model_ad"],
            k["yil_baslangic"],
            k["yil_bitis"],
            k["nesil_sayisi"],
            k["motor_sayisi"],
            k["govdeler"],
            k["kaynak"],
        )
        for k in katalog
    ]
    conn.executemany(
        """
        INSERT INTO marka_model_katalogu (
            marka_slug, marka_ad, model_slug, model_ad, yil_baslangic,
            yil_bitis, nesil_sayisi, motor_sayisi, govdeler, kaynak
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        satirlar,
    )
    return len(satirlar)


def indeksle_ve_sikistir(conn: sqlite3.Connection) -> None:
    conn.executescript(
        """
        CREATE INDEX idx_arac_marka_model ON arac_motorlari (make_slug, model_slug);
        CREATE INDEX idx_arac_yil ON arac_motorlari (gen_year_start, gen_year_end);
        CREATE INDEX idx_obd_kategori ON obd_kodlari (projectalpha_kategori, projectalpha_kendin_yap);
        CREATE INDEX idx_filtre_marka_model ON yag_filtreleri (make_slug, model_slug);
        CREATE INDEX idx_filtre_motor_kodu ON yag_filtreleri (engine_code);
        CREATE INDEX idx_katalog_marka_model ON arac_katalogu (make_slug, model_slug);
        CREATE INDEX idx_ev_marka_model ON elektrikli_araclar (make_slug, model_slug);
        CREATE INDEX idx_tr100_marka_model ON turkiye_ilk100 (marka_slug, model_slug);
        CREATE INDEX idx_mmk_marka_model ON marka_model_katalogu (marka_slug, model_slug);
        VACUUM;
        """
    )


def sadelestir(conn: sqlite3.Connection) -> dict[str, int]:
    """Veritabanını Türkiye pazarındaki markalara ve 2000 sonrası nesillere indirir; ABD'ye özel nesilleri atar.

    OBD tabloları markadan bağımsız olduğu için olduğu gibi kalır. Silinen satır sayılarını döndürür.
    """
    markalar = set(TURKIYE_MARKALARI)
    tablolar = {r[0] for r in conn.execute("SELECT name FROM sqlite_master WHERE type='table'")}
    if "turkiye_ilk100" in tablolar:
        for satir in conn.execute("SELECT marka_slug, gor3a_marka_slug, ev_marka_slug FROM turkiye_ilk100"):
            markalar.update(x for x in satir if x)
    yer = ",".join("?" * len(markalar))
    m = sorted(markalar)
    silinen: dict[str, int] = {}

    def sil(tablo: str, kosul: str, parametre: list[Any]) -> None:
        if tablo in tablolar:
            silinen[tablo] = conn.execute(f"DELETE FROM {tablo} WHERE {kosul}", parametre).rowcount

    sil(
        "arac_motorlari",
        f"make_slug NOT IN ({yer}) OR (gen_year_end IS NOT NULL AND gen_year_end < ?) "
        "OR generation LIKE '%(US)%' OR generation LIKE '%USA%'",
        [*m, EN_ESKI_YIL],
    )
    sil("arac_katalogu", f"make_slug NOT IN ({yer}) OR (year_end IS NOT NULL AND year_end < ?)", [*m, EN_ESKI_YIL])
    sil("elektrikli_araclar", f"make_slug NOT IN ({yer})", m)
    sil("yag_filtreleri", f"make_slug NOT IN ({yer}) OR year < ?", [*m, EN_ESKI_YIL])
    if {"filtre_setleri", "yag_filtreleri"} <= tablolar:
        silinen["filtre_setleri"] = conn.execute(
            "DELETE FROM filtre_setleri WHERE filter_set_id NOT IN "
            "(SELECT DISTINCT filter_set_id FROM yag_filtreleri WHERE filter_set_id IS NOT NULL)"
        ).rowcount
    if "veri_kaynaklari" in tablolar:
        for kaynak_id, tablo in (
            ("gor3a-vehicles", "arac_motorlari"),
            ("vehiclesdb", "arac_katalogu"),
            ("open-ev-data", "elektrikli_araclar"),
            ("carbonautorepair-oilspec", "yag_filtreleri"),
        ):
            if tablo in tablolar:
                conn.execute(
                    "UPDATE veri_kaynaklari SET kayit_sayisi = (SELECT COUNT(*) FROM " + tablo + ") WHERE id = ?",
                    (kaynak_id,),
                )
    conn.commit()
    return silinen


def veritabani_sadelestir() -> None:
    """Var olan veritabanını yeniden indirmeden sadeleştirir ve VACUUM ile küçültür."""
    once = DB_YOLU.stat().st_size / (1024 * 1024)
    conn = sqlite3.connect(DB_YOLU)
    try:
        for tablo, sayi in sadelestir(conn).items():
            print(f"  - {tablo}: {sayi:,} satır silindi")
        conn.execute("VACUUM")
    finally:
        conn.close()
    print(f"Sadeleştirildi: {once:.2f} MB -> {DB_YOLU.stat().st_size / (1024 * 1024):.2f} MB")


def veritabani_derle() -> None:
    if DB_YOLU.exists():
        DB_YOLU.unlink()
    conn = sqlite3.connect(DB_YOLU)
    try:
        sema_olustur(conn)
        print("SQLite derleme başladı:")
        arac_sayisi = derle_gor3a(conn)
        print(f"  + arac_motorlari: {arac_sayisi:,} motor")
        dtc_sayisi, pid_sayisi = derle_obdex(conn)
        print(f"  + obd_kodlari: {dtc_sayisi:,} kod, obd_pidleri: {pid_sayisi:,} PID")
        filtre_sayisi, set_sayisi = derle_oilspec(conn)
        print(f"  + yag_filtreleri: {filtre_sayisi:,} satır, filtre_setleri: {set_sayisi:,} set")
        katalog_sayisi = derle_vehiclesdb(conn)
        print(f"  + arac_katalogu (vehiclesdb binek+ticari): {katalog_sayisi:,} model")
        ev_sayisi = derle_openev(conn)
        print(f"  + elektrikli_araclar (open-ev-data): {ev_sayisi:,} varyant")
        tr100_sayisi = derle_turkiye_ilk100(conn)
        print(f"  + turkiye_ilk100: {tr100_sayisi} model")
        mmk_sayisi = derle_marka_model_katalogu(conn)
        print(f"  + marka_model_katalogu: {mmk_sayisi} kanonik model")

        conn.executemany(
            """
            INSERT INTO veri_kaynaklari (
                id, ad, repo_url, surum, lisans, ticari_uygun, atif_gerekli, kaynak_notu, kayit_sayisi
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            [
                (
                    "gor3a-vehicles",
                    "gor3a/vehicle-makes-models",
                    "https://github.com/gor3a/vehicle-makes-models",
                    GOR3A_SURUM,
                    "ODbL-1.0 (Veri) / MIT (Kod)",
                    1,
                    1,
                    "Marka, model, nesil yılları, motor gücü/torku, lastik ölçüsü ve yakıt deposu bilgileri. Ticari kullanımda kaynak gösterimi gerekir.",
                    arac_sayisi,
                ),
                (
                    "vehiclesdb",
                    "vehiclesdb/vehiclesdb",
                    "https://github.com/vehiclesdb/vehiclesdb",
                    VEHICLESDB_SURUM,
                    "CC-BY-4.0 (Veri) / MIT (Kod)",
                    1,
                    1,
                    "Binek (car) ve hafif ticari (van) araç kataloğu, bölgesel eşadlar (aliases) ve popülerlik sıralamaları.",
                    katalog_sayisi,
                ),
                (
                    "open-ev-data",
                    "open-ev-data/open-ev-data-dataset",
                    "https://github.com/open-ev-data/open-ev-data-dataset",
                    OPENEV_SURUM,
                    "CDLA-Permissive-2.0",
                    1,
                    1,
                    "Elektrikli araçlar için batarya kapasitesi (kWh), AC/DC şarj gücü (kW), soket tipi ve WLTP menzil verileri.",
                    ev_sayisi,
                ),
                (
                    "foerbsnavi-obdex",
                    "foerbsnavi/OBDex",
                    "https://github.com/foerbsnavi/OBDex",
                    "HEAD",
                    "CC0-1.0 (Veri) / MIT (Kod)",
                    1,
                    0,
                    "İncelenmiş SAE J2012 OBD-II arıza kodları, belirtiler, olası nedenler, kendin-yap uygunluğu ve doğrulanmış kaynak bağlantıları.",
                    dtc_sayisi + pid_sayisi,
                ),
                (
                    "carbonautorepair-oilspec",
                    "carbonautorepair/oilspec-commons",
                    "https://github.com/carbonautorepair/oilspec-commons",
                    "HEAD",
                    "CC0-1.0",
                    1,
                    0,
                    "Araç/motor bazlı yağ filtresi eşdeğer parça numaraları (WIX, Mobil 1, K&N, MicroGard).",
                    filtre_sayisi,
                ),
            ],
        )
        conn.commit()
        print("Türkiye pazarına göre sadeleştiriliyor...")
        for tablo, sayi in sadelestir(conn).items():
            print(f"  - {tablo}: {sayi:,} satır silindi")
        print("İndeksleniyor ve sıkıştırılıyor (VACUUM)...")
        indeksle_ve_sikistir(conn)
        conn.commit()
    finally:
        conn.close()

    boyut_mb = DB_YOLU.stat().st_size / (1024 * 1024)
    print(f"Hazır: {DB_YOLU} ({boyut_mb:.2f} MB)")


def main() -> int:
    parser = argparse.ArgumentParser(description="Açık kaynak otomotiv veri tabanını indirir ve SQLite olarak derler.")
    grup = parser.add_mutually_exclusive_group()
    grup.add_argument("--yalniz-indir", action="store_true", help="Yalnızca ham dosyaları .cache/ altına indirir")
    grup.add_argument("--yalniz-derle", action="store_true", help="Önbellekteki dosyalardan SQLite veritabanını kurar")
    grup.add_argument(
        "--yalniz-sadelestir",
        action="store_true",
        help="Var olan veritabanını Türkiye markaları ve 2000 sonrası nesillerle sınırlar (indirme yapmaz)",
    )
    args = parser.parse_args()

    if args.yalniz_sadelestir:
        veritabani_sadelestir()
        return 0

    if not args.yalniz_derle:
        tum_dosyalari_indir()
    if not args.yalniz_indir:
        veritabani_derle()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
