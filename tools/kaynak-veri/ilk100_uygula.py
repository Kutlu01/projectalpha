#!/usr/bin/env python3
"""Türkiye İlk 100 araç kataloğunu mevcut content/araclar.yaml dosyasına uygular.

Kurallar:
- Mevcut motor_aileleri, mevcut 12 model, slug'lar, yayinda bayrakları ve degerler AYNEN korunur.
- Yeni eklenen 88 model (ve yeni markalar) yayinda: false olarak eklenir.
- Yeni motorlara yalnızca otomotiv_kaynak.sqlite içinden kesin eşleşen tork, yakıt deposu ve
  EV batarya/şarj/menzil verileri kaynak alanıyla yazılır; tahmin veya uydurma sayı eklenmez.
"""

from __future__ import annotations

import copy
import re
import sqlite3
import sys
from pathlib import Path
from typing import Any

import yaml

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

KOK_DIZIN = Path(__file__).resolve().parent
REPO_KOKU = KOK_DIZIN.parents[1]
ARACLAR_YAML = REPO_KOKU / "content" / "araclar.yaml"
DB_YOLU = KOK_DIZIN / "otomotiv_kaynak.sqlite"

sys.path.insert(0, str(KOK_DIZIN))
from turkiye_katalogu import MARKA_SIRASI, TURKIYE_ILK_100, YENI_MOTOR_AILELERI  # noqa: E402

GOR3A_KAYNAK = "https://github.com/gor3a/vehicle-makes-models (ODbL-1.0)"
OPENEV_KAYNAK = "https://github.com/open-ev-data/open-ev-data-dataset (CDLA-Permissive-2.0)"


def yaml_metin(v: Any) -> str:
    s = str(v).replace('"', '\\"')
    return f'"{s}"'


def yaml_deger_str(v: Any) -> str:
    s = str(v)
    if s.isdigit() or any(c in s for c in (":", "#", "!", "&", "*", "[", "]", "{", "}", "'", '"')):
        return yaml_metin(s)
    return s


def _ev_degerleri_bul(
    conn: sqlite3.Connection,
    ev_marka: str | None,
    ev_model: str | None,
    guc_hp: int,
) -> list[dict[str, str]]:
    if not (ev_marka and ev_model):
        return []
    satirlar = conn.execute(
        """
        SELECT power_hp, battery_net_kwh, battery_gross_kwh, dc_max_kw, wltp_range_km
        FROM elektrikli_araclar
        WHERE make_slug = ? AND model_slug = ? AND power_hp IS NOT NULL
        ORDER BY ABS(power_hp - ?), year DESC
        """,
        (ev_marka, ev_model, guc_hp),
    ).fetchall()
    if not satirlar:
        return []

    en_yakin_hp = satirlar[0][0]
    if abs(en_yakin_hp - guc_hp) > 25:
        return []
    adaylar = [r for r in satirlar if r[0] == en_yakin_hp]
    ilk = adaylar[0]

    degerler: list[dict[str, str]] = []
    bat = ilk[1] or ilk[2]
    if bat and all((r[1] or r[2]) == bat for r in adaylar[:3]):
        degerler.append({
            "anahtar": "batarya_net",
            "deger": f"{float(bat):g}",
            "birim": "kWh",
            "kaynak": OPENEV_KAYNAK,
        })
    dc = ilk[3]
    if dc and all(r[3] == dc for r in adaylar[:3]):
        degerler.append({
            "anahtar": "dc_sarj_maks",
            "deger": f"{float(dc):g}",
            "birim": "kW",
            "kaynak": OPENEV_KAYNAK,
        })
    wltp = ilk[4]
    if wltp and all(r[4] == wltp for r in adaylar[:3]):
        degerler.append({
            "anahtar": "wltp_menzil",
            "deger": f"{int(round(float(wltp)))}",
            "birim": "km",
            "kaynak": OPENEV_KAYNAK,
        })
    return degerler


def _gor3a_degerleri_bul(
    conn: sqlite3.Connection,
    gor3a_marka: str,
    gor3a_model: str,
    yil_baslangic: int,
    guc_hp: int,
    yakit: str,
) -> list[dict[str, str]]:
    if yakit == "elektrik":
        return []

    kabul_yakitlar = {"benzin", "lpg", "hibrit"} if yakit in ("benzin", "lpg", "hibrit") else {"dizel"}
    satirlar = conn.execute(
        """
        SELECT power_hp, torque_nm, fuel_capacity_l, projectalpha_yakit, gen_year_start
        FROM arac_motorlari
        WHERE make_slug = ? AND model_slug = ? AND power_hp IS NOT NULL
        """,
        (gor3a_marka, gor3a_model),
    ).fetchall()
    if not satirlar:
        return []

    uygun = [
        r for r in satirlar
        if r[3] in kabul_yakitlar and abs(r[0] - guc_hp) <= 8
    ]
    if not uygun:
        return []

    # Nesil yılına yakın olanları öne al
    yil_uygun = [r for r in uygun if r[4] is None or r[4] >= yil_baslangic - 2]
    havuz = yil_uygun or uygun

    en_az_fark = min(abs(r[0] - guc_hp) for r in havuz)
    en_yakinlar = [r for r in havuz if abs(r[0] - guc_hp) == en_az_fark]

    degerler: list[dict[str, str]] = []
    torklar = {int(r[1]) for r in en_yakinlar if r[1] and int(r[1]) > 0}
    if len(torklar) == 1:
        degerler.append({
            "anahtar": "tork",
            "deger": str(next(iter(torklar))),
            "birim": "Nm",
            "kaynak": GOR3A_KAYNAK,
        })

    depolar = {round(float(r[2]), 1) for r in en_yakinlar if r[2] and float(r[2]) >= 25}
    if len(depolar) == 1:
        val = next(iter(depolar))
        degerler.append({
            "anahtar": "yakit_deposu",
            "deger": f"{val:g}",
            "birim": "L",
            "kaynak": GOR3A_KAYNAK,
        })
    return degerler


def araclar_yaml_yaz(veri: dict[str, Any]) -> str:
    lines: list[str] = [
        "# Araç ağacı: marka > model > nesil > motor. Motor slug'ları kullanıcı garajında saklanır, değiştirmeyin.",
        "# Henüz hazır olmayan bir düğüm için yayinda: false yazın.",
        "motor_aileleri:",
    ]
    for f in veri["motor_aileleri"]:
        lines.append(f"  - kod: {yaml_deger_str(f['kod'])}")
        lines.append(f"    ad: {yaml_deger_str(f['ad'])}")
        lines.append(f"    yakit: {f['yakit']}")

    lines.append("")
    lines.append("markalar:")
    for marka in veri["markalar"]:
        lines.append(f"  - slug: {yaml_deger_str(marka['slug'])}")
        lines.append(f"    ad: {yaml_deger_str(marka['ad'])}")
        if "sira" in marka and marka["sira"] is not None:
            lines.append(f"    sira: {marka['sira']}")
        if marka.get("yayinda") is False:
            lines.append("    yayinda: false")
        lines.append("    modeller:")
        for model in marka["modeller"]:
            lines.append(f"      - slug: {yaml_deger_str(model['slug'])}")
            lines.append(f"        ad: {yaml_deger_str(model['ad'])}")
            if "sira" in model and model["sira"] is not None:
                lines.append(f"        sira: {model['sira']}")
            if model.get("yayinda") is False:
                lines.append("        yayinda: false")
            lines.append("        nesiller:")
            for nesil in model["nesiller"]:
                lines.append(f"          - slug: {yaml_deger_str(nesil['slug'])}")
                lines.append(f"            ad: {yaml_deger_str(nesil['ad'])}")
                lines.append(f"            yil_baslangic: {nesil['yil_baslangic']}")
                if nesil.get("yil_bitis") is not None:
                    lines.append(f"            yil_bitis: {nesil['yil_bitis']}")
                govde = nesil.get("govde") or []
                lines.append(f"            govde: [{', '.join(govde)}]")
                if nesil.get("yayinda") is False:
                    lines.append("            yayinda: false")
                lines.append("            motorlar:")
                for motor in nesil["motorlar"]:
                    lines.append(f"              - slug: {yaml_deger_str(motor['slug'])}")
                    lines.append(f"                ad: {yaml_deger_str(motor['ad'])}")
                    lines.append(f"                aile: {yaml_deger_str(motor['aile'])}")
                    if motor.get("guc_hp") is not None:
                        lines.append(f"                guc_hp: {motor['guc_hp']}")
                    if motor.get("sanziman") is not None:
                        lines.append(f"                sanziman: {motor['sanziman']}")
                    if motor.get("yayinda") is False:
                        lines.append("                yayinda: false")
                    degerler = motor.get("degerler") or []
                    if degerler:
                        lines.append("                degerler:")
                        for d in degerler:
                            lines.append(f"                  - anahtar: {d['anahtar']}")
                            lines.append(f"                    deger: {yaml_metin(d['deger'])}")
                            if d.get("birim"):
                                lines.append(f"                    birim: {d['birim']}")
                            lines.append(f"                    kaynak: {yaml_metin(d['kaynak'])}")
    return "\n".join(lines) + "\n"


def uygula() -> None:
    if not DB_YOLU.exists():
        raise FileNotFoundError(f"Veritabanı bulunamadı: {DB_YOLU}")

    mevcut_veri = yaml.safe_load(ARACLAR_YAML.read_text(encoding="utf-8"))
    veri = copy.deepcopy(mevcut_veri)

    # 1. Yeni motor ailelerini ekle (mevcutlara dokunma)
    mevcut_aile_kodlari = {f["kod"] for f in veri["motor_aileleri"]}
    eklenen_aile = 0
    for f in YENI_MOTOR_AILELERI:
        if f["kod"] not in mevcut_aile_kodlari:
            veri["motor_aileleri"].append(dict(f))
            mevcut_aile_kodlari.add(f["kod"])
            eklenen_aile += 1

    aile_yakit = {f["kod"]: f["yakit"] for f in veri["motor_aileleri"]}
    marka_sozluk = {m["slug"]: m for m in veri["markalar"]}

    conn = sqlite3.connect(f"file:{DB_YOLU}?mode=ro", uri=True)
    eklenen_model = 0
    eklenen_motor = 0
    eklenen_deger = 0

    try:
        for item in TURKIYE_ILK_100:
            if item["mevcut"]:
                continue

            mk_slug = item["marka_slug"]
            md_slug = item["model_slug"]

            marka = marka_sozluk.get(mk_slug)
            if marka is None:
                mk_ad, mk_sira = MARKA_SIRASI[mk_slug]
                marka = {
                    "slug": mk_slug,
                    "ad": mk_ad,
                    "sira": mk_sira,
                    "yayinda": False,
                    "modeller": [],
                }
                veri["markalar"].append(marka)
                marka_sozluk[mk_slug] = marka

            mevcut_modeller = {m["slug"] for m in marka["modeller"]}
            if md_slug in mevcut_modeller:
                continue

            max_sira = max((m.get("sira") or 0 for m in marka["modeller"]), default=0)
            yeni_model: dict[str, Any] = {
                "slug": md_slug,
                "ad": item["model_ad"],
                "sira": max_sira + 1,
            }
            # Yayınlanmış markaların (renault, fiat, toyota) altına eklenen yeni modeller yayında olmamalı
            if marka.get("yayinda", True) is True:
                yeni_model["yayinda"] = False

            nesiller_out: list[dict[str, Any]] = []
            for n in item["nesiller"]:
                n_kopya = copy.deepcopy(n)
                for motor in n_kopya["motorlar"]:
                    yakit = aile_yakit[motor["aile"]]
                    degerler: list[dict[str, str]] = []
                    if yakit == "elektrik":
                        degerler.extend(
                            _ev_degerleri_bul(
                                conn,
                                item.get("ev_marka_slug"),
                                item.get("ev_model_slug"),
                                motor["guc_hp"],
                            )
                        )
                    degerler.extend(
                        _gor3a_degerleri_bul(
                            conn,
                            item["gor3a_marka_slug"],
                            item["gor3a_model_slug"],
                            n_kopya["yil_baslangic"],
                            motor["guc_hp"],
                            yakit,
                        )
                    )
                    if degerler:
                        motor["degerler"] = degerler
                        eklenen_deger += len(degerler)
                    eklenen_motor += 1
                nesiller_out.append(n_kopya)

            yeni_model["nesiller"] = nesiller_out
            marka["modeller"].append(yeni_model)
            eklenen_model += 1
    finally:
        conn.close()

    yaml_metni = araclar_yaml_yaz(veri)
    ARACLAR_YAML.write_text(yaml_metni, encoding="utf-8")

    toplam_model = sum(len(m["modeller"]) for m in veri["markalar"])
    toplam_motor = sum(
        len(e["motorlar"])
        for m in veri["markalar"]
        for mo in m["modeller"]
        for e in mo["nesiller"]
    )
    print(
        f"content/araclar.yaml güncellendi: +{eklenen_aile} aile, +{eklenen_model} model, "
        f"+{eklenen_motor} motor, +{eklenen_deger} kaynaklı teknik değer."
    )
    print(f"Toplam: {len(veri['markalar'])} marka, {toplam_model} model, {toplam_motor} motor.")


if __name__ == "__main__":
    uygula()
