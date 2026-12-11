"""Türkiye'de en çok satılan ve trafikte en yaygın ilk 100 araç kataloğu.

İlk 12 model `content/araclar.yaml` içinde zaten tanımlıdır (4 MVP + 8 ikinci dalga).
Kalan 88 model, hafif ticari (Doblo, Fiorino, Tourneo Courier, Caddy, Berlingo, Rifter, Combo, Kangoo, Transit)
ve popüler elektrikli/hibrit/SUV modelleriyle birlikte toplam 100 modeli tamamlar.
"""

from __future__ import annotations

from typing import Any

# Mevcut content/araclar.yaml içindeki motor_aileleri'ne eklenecek yeni aileler.
# yakit ∈ {benzin, dizel, hibrit, elektrik, lpg}
YENI_MOTOR_AILELERI: list[dict[str, str]] = [
    {"kod": "EV", "ad": "Elektrikli", "yakit": "elektrik"},
    {"kod": "ETEC16", "ad": "1.6 E-Tech Hybrid", "yakit": "hibrit"},
    {"kod": "ECOLPG10", "ad": "1.0 ECO-G LPG", "yakit": "lpg"},
    {"kod": "K4M", "ad": "1.6 16V", "yakit": "benzin"},
    {"kod": "D4F", "ad": "1.2 16V", "yakit": "benzin"},
    {"kod": "GSE10", "ad": "1.0 FireFly Turbo", "yakit": "benzin"},
    {"kod": "GSE13", "ad": "1.3 FireFly Turbo", "yakit": "benzin"},
    {"kod": "GSE15", "ad": "1.5 Hybrid", "yakit": "hibrit"},
    {"kod": "HYB15", "ad": "1.5 Hybrid", "yakit": "hibrit"},
    {"kod": "HYB16", "ad": "1.6 Hybrid", "yakit": "hibrit"},
    {"kod": "PHEV15", "ad": "1.5 Plug-in Hybrid", "yakit": "hibrit"},
    {"kod": "D4D24", "ad": "2.4 D-4D", "yakit": "dizel"},
    {"kod": "TSI12", "ad": "1.2 TSI", "yakit": "benzin"},
    {"kod": "TSI14", "ad": "1.4 TSI", "yakit": "benzin"},
    {"kod": "ECOBOOST10", "ad": "1.0 EcoBoost", "yakit": "benzin"},
    {"kod": "ECOBOOST15", "ad": "1.5 EcoBoost", "yakit": "benzin"},
    {"kod": "TDCI15", "ad": "1.5 TDCi / EcoBlue", "yakit": "dizel"},
    {"kod": "ECOBLUE20", "ad": "2.0 EcoBlue", "yakit": "dizel"},
    {"kod": "TIVCT15", "ad": "1.5 Ti-VCT", "yakit": "benzin"},
    {"kod": "MPI10", "ad": "1.0 MPi", "yakit": "benzin"},
    {"kod": "MPI14", "ad": "1.4 MPi", "yakit": "benzin"},
    {"kod": "MPI16", "ad": "1.6 MPi", "yakit": "benzin"},
    {"kod": "TGDI16", "ad": "1.6 T-GDi", "yakit": "benzin"},
    {"kod": "CRDI16", "ad": "1.6 CRDi", "yakit": "dizel"},
    {"kod": "DV6", "ad": "1.6 HDi / BlueHDi", "yakit": "dizel"},
    {"kod": "B16DT", "ad": "1.6 CDTI", "yakit": "dizel"},
    {"kod": "A14NET", "ad": "1.4 Turbo", "yakit": "benzin"},
    {"kod": "R16A", "ad": "1.6 i-VTEC", "yakit": "benzin"},
    {"kod": "L15Z", "ad": "1.5 i-VTEC", "yakit": "benzin"},
    {"kod": "L15HEV", "ad": "1.5 e:HEV Hybrid", "yakit": "hibrit"},
    {"kod": "DIGT10", "ad": "1.0 DIG-T", "yakit": "benzin"},
    {"kod": "DIGT13", "ad": "1.3 DIG-T", "yakit": "benzin"},
    {"kod": "EPOWER15", "ad": "1.5 e-POWER", "yakit": "hibrit"},
    {"kod": "R9M", "ad": "1.6 dCi", "yakit": "dizel"},
    {"kod": "K14D", "ad": "1.4 Boosterjet Hybrid", "yakit": "hibrit"},
    {"kod": "ACT16", "ad": "1.6 TGDI", "yakit": "benzin"},
    {"kod": "PT15T", "ad": "1.5 Turbo", "yakit": "benzin"},
    {"kod": "B38", "ad": "1.5 Turbo", "yakit": "benzin"},
    {"kod": "B48T16", "ad": "1.6 Turbo", "yakit": "benzin"},
    {"kod": "B47", "ad": "2.0 Dizel", "yakit": "dizel"},
    {"kod": "M264", "ad": "1.5 Turbo", "yakit": "benzin"},
]


def _e(slug: str, ad: str, aile: str, guc_hp: int, sanziman: str | None = None) -> dict[str, Any]:
    out: dict[str, Any] = {"slug": slug, "ad": ad, "aile": aile, "guc_hp": guc_hp}
    if sanziman:
        out["sanziman"] = sanziman
    return out


def _m(
    sira: int,
    marka_slug: str,
    marka_ad: str,
    model_slug: str,
    model_ad: str,
    sinif: str,
    *,
    gor3a_marka: str | None = None,
    gor3a_model: str | None = None,
    ev_marka: str | None = None,
    ev_model: str | None = None,
    mevcut: bool = False,
    nesiller: list[dict[str, Any]] | None = None,
) -> dict[str, Any]:
    return {
        "sira": sira,
        "marka_slug": marka_slug,
        "marka_ad": marka_ad,
        "model_slug": model_slug,
        "model_ad": model_ad,
        "sinif": sinif,
        "gor3a_marka_slug": gor3a_marka or marka_slug,
        "gor3a_model_slug": gor3a_model or model_slug,
        "ev_marka_slug": ev_marka,
        "ev_model_slug": ev_model,
        "mevcut": mevcut,
        "nesiller": nesiller or [],
    }


def _nesil(
    slug: str,
    ad: str,
    yil_baslangic: int,
    govde: list[str],
    motorlar: list[dict[str, Any]],
    yil_bitis: int | None = None,
) -> dict[str, Any]:
    d: dict[str, Any] = {
        "slug": slug,
        "ad": ad,
        "yil_baslangic": yil_baslangic,
        "govde": govde,
        "motorlar": motorlar,
    }
    if yil_bitis is not None:
        d["yil_bitis"] = yil_bitis
    return d


# Marka meta bilgileri (content/araclar.yaml sırası)
MARKA_SIRASI: dict[str, tuple[str, int]] = {
    "renault": ("Renault", 1),
    "fiat": ("Fiat", 2),
    "toyota": ("Toyota", 3),
    "volkswagen": ("Volkswagen", 4),
    "hyundai": ("Hyundai", 5),
    "dacia": ("Dacia", 6),
    "opel": ("Opel", 7),
    "peugeot": ("Peugeot", 8),
    "honda": ("Honda", 9),
    "ford": ("Ford", 10),
    "citroen": ("Citroën", 11),
    "togg": ("Togg", 12),
    "chery": ("Chery", 13),
    "skoda": ("Škoda", 14),
    "kia": ("Kia", 15),
    "nissan": ("Nissan", 16),
    "byd": ("BYD", 17),
    "tesla": ("Tesla", 18),
    "mg": ("MG", 19),
    "seat": ("SEAT", 20),
    "cupra": ("CUPRA", 21),
    "mercedes-benz": ("Mercedes-Benz", 22),
    "bmw": ("BMW", 23),
    "audi": ("Audi", 24),
}


TURKIYE_ILK_100: list[dict[str, Any]] = [
    # === 1–12: content/araclar.yaml içinde hâlihazırda tanımlı 12 model ===
    _m(1, "renault", "Renault", "clio", "Clio", "B-Hatchback", mevcut=True),
    _m(2, "fiat", "Fiat", "egea", "Egea", "C-Sedan/HB/SW", gor3a_model="tipo", mevcut=True),
    _m(3, "renault", "Renault", "megane", "Megane", "C-Sedan/HB/SW", mevcut=True),
    _m(4, "toyota", "Toyota", "corolla", "Corolla", "C-Sedan/HB", mevcut=True),
    _m(5, "togg", "Togg", "t10x", "T10X", "C-SUV (Elektrikli)", nesiller=[
        _nesil("t10x-1", "T10X", 2023, ["suv"], [
            _e("togg-t10x-rwd-218", "Elektrikli 218 hp (V1/V2 RWD)", "EV", 218, "otomatik"),
        ]),
    ]),
    _m(6, "dacia", "Dacia", "duster", "Duster", "C-SUV", mevcut=True),
    _m(7, "hyundai", "Hyundai", "i20", "i20", "B-Hatchback", mevcut=True),
    _m(8, "peugeot", "Peugeot", "2008", "2008", "B-SUV", mevcut=True),
    _m(9, "opel", "Opel", "corsa", "Corsa", "B-Hatchback", mevcut=True),
    _m(10, "dacia", "Dacia", "sandero", "Sandero", "B-Hatchback", mevcut=True),
    _m(11, "volkswagen", "Volkswagen", "polo", "Polo", "B-Hatchback", mevcut=True),
    _m(12, "volkswagen", "Volkswagen", "golf", "Golf", "C-Hatchback", mevcut=True),
    _m(13, "honda", "Honda", "civic", "Civic", "C-Sedan", mevcut=True),

    # === 14–21: Renault (+8) ===
    _m(14, "renault", "Renault", "taliant", "Taliant", "B-Sedan", gor3a_marka="dacia", gor3a_model="logan", nesiller=[
        _nesil("taliant-1", "Taliant", 2021, ["sedan"], [
            _e("renault-taliant-10tce-90", "1.0 TCe 90 hp X-tronic", "H4D", 90, "cvt"),
            _e("renault-taliant-10sce-65", "1.0 SCe 65 hp", "B4D", 65, "manuel"),
        ]),
    ]),
    _m(15, "renault", "Renault", "austral", "Austral", "C-SUV", nesiller=[
        _nesil("austral-1", "Austral", 2023, ["suv"], [
            _e("renault-austral-13tce-160", "1.3 TCe Mild Hybrid 160 hp", "H5H", 160, "otomatik"),
            _e("renault-austral-12etech-200", "1.2 E-Tech Full Hybrid 200 hp", "ETEC16", 200, "otomatik"),
        ]),
    ]),
    _m(16, "renault", "Renault", "captur", "Captur", "B-SUV", nesiller=[
        _nesil("captur-2", "Captur (2. nesil)", 2020, ["suv"], [
            _e("renault-captur-2-13tce-140", "1.3 TCe 140 hp EDC", "H5H", 140, "edc"),
            _e("renault-captur-2-10tce-90", "1.0 TCe 90 hp", "H4D", 90, "manuel"),
        ]),
    ]),
    _m(17, "renault", "Renault", "fluence", "Fluence", "C-Sedan", nesiller=[
        _nesil("fluence-1", "Fluence", 2009, ["sedan"], [
            _e("renault-fluence-15dci-110", "1.5 dCi 110 hp", "K9K", 110, "manuel"),
            _e("renault-fluence-15dci-110-edc", "1.5 dCi 110 hp EDC", "K9K", 110, "edc"),
            _e("renault-fluence-16-110", "1.6 16V 110 hp", "K4M", 110, "manuel"),
        ], yil_bitis=2017),
    ]),
    _m(18, "renault", "Renault", "symbol", "Symbol", "B-Sedan", gor3a_model="clio-symbol-thalia", nesiller=[
        _nesil("symbol-3", "Symbol (3. nesil)", 2013, ["sedan"], [
            _e("renault-symbol-3-15dci-90", "1.5 dCi 90 hp", "K9K", 90, "manuel"),
            _e("renault-symbol-3-09tce-90", "0.9 TCe 90 hp", "H4B", 90, "manuel"),
        ], yil_bitis=2021),
    ]),
    _m(19, "renault", "Renault", "kadjar", "Kadjar", "C-SUV", nesiller=[
        _nesil("kadjar-1", "Kadjar", 2015, ["suv"], [
            _e("renault-kadjar-15dci-110", "1.5 dCi 110 hp EDC", "K9K", 110, "edc"),
            _e("renault-kadjar-13tce-140", "1.3 TCe 140 hp", "H5H", 140, "manuel"),
        ], yil_bitis=2022),
    ]),
    _m(20, "renault", "Renault", "kangoo", "Kangoo", "Hafif Ticari (MPV)", nesiller=[
        _nesil("kangoo-3", "Kangoo (3. nesil)", 2021, ["sw"], [
            _e("renault-kangoo-3-15dci-95", "1.5 Blue dCi 95 hp", "K9K", 95, "manuel"),
            _e("renault-kangoo-3-13tce-130", "1.3 TCe 130 hp EDC", "H5H", 130, "edc"),
        ]),
    ]),
    _m(21, "renault", "Renault", "megane-e-tech", "Megane E-Tech", "C-SUV (Elektrikli)", ev_marka="renault", ev_model="megane_e_tech", nesiller=[
        _nesil("megane-e-tech-1", "Megane E-Tech Electric", 2022, ["suv"], [
            _e("renault-megane-etech-ev60-220", "EV60 220 hp", "EV", 220, "otomatik"),
        ]),
    ]),

    # === 22–26: Fiat (+5) ===
    _m(22, "fiat", "Fiat", "fiorino", "Fiorino", "Hafif Ticari", nesiller=[
        _nesil("fiorino-1", "Fiorino Combi", 2008, ["sw"], [
            _e("fiat-fiorino-13mjt-95", "1.3 Multijet 95 hp", "MJT13", 95, "manuel"),
            _e("fiat-fiorino-14fire-77", "1.4 Fire 77 hp", "FIRE14", 77, "manuel"),
        ], yil_bitis=2024),
    ]),
    _m(23, "fiat", "Fiat", "doblo", "Doblo", "Hafif Ticari", nesiller=[
        _nesil("doblo-4", "Doblo (4. nesil)", 2015, ["sw"], [
            _e("fiat-doblo-4-16mjt-120", "1.6 Multijet 120 hp", "MJT16", 120, "manuel"),
            _e("fiat-doblo-4-13mjt-95", "1.3 Multijet 95 hp", "MJT13", 95, "manuel"),
        ], yil_bitis=2022),
        _nesil("doblo-5", "Doblo (5. nesil)", 2023, ["sw"], [
            _e("fiat-doblo-5-15hdi-130", "1.5 BlueHDi 130 hp", "DV5", 130, "otomatik"),
        ]),
    ]),
    _m(24, "fiat", "Fiat", "linea", "Linea", "B-Sedan", nesiller=[
        _nesil("linea-1", "Linea", 2007, ["sedan"], [
            _e("fiat-linea-13mjt-95", "1.3 Multijet 95 hp", "MJT13", 95, "manuel"),
            _e("fiat-linea-14fire-77", "1.4 Fire 77 hp", "FIRE14", 77, "manuel"),
        ], yil_bitis=2018),
    ]),
    _m(25, "fiat", "Fiat", "500x", "500X", "B-SUV", nesiller=[
        _nesil("500x-1", "500X", 2015, ["suv"], [
            _e("fiat-500x-15hybrid-130", "1.5 Hybrid 130 hp", "GSE15", 130, "otomatik"),
            _e("fiat-500x-16mjt-120", "1.6 Multijet 120 hp", "MJT16", 120, "manuel"),
        ]),
    ]),
    _m(26, "fiat", "Fiat", "600", "600", "B-SUV", ev_marka="fiat", ev_model="600e", nesiller=[
        _nesil("600-1", "600", 2023, ["suv"], [
            _e("fiat-600-12hybrid-100", "1.2 Hybrid 100 hp", "EB2", 100, "otomatik"),
            _e("fiat-600e-156", "Elektrikli 156 hp", "EV", 156, "otomatik"),
        ]),
    ]),

    # === 27–31: Toyota (+5) ===
    _m(27, "toyota", "Toyota", "c-hr", "C-HR", "C-SUV", nesiller=[
        _nesil("c-hr-2", "C-HR (2. nesil)", 2023, ["suv"], [
            _e("toyota-chr-2-18hybrid-140", "1.8 Hybrid 140 hp", "2ZR", 140, "cvt"),
        ]),
        _nesil("c-hr-1", "C-HR (1. nesil)", 2016, ["suv"], [
            _e("toyota-chr-1-18hybrid-122", "1.8 Hybrid 122 hp", "2ZR", 122, "cvt"),
        ], yil_bitis=2023),
    ]),
    _m(28, "toyota", "Toyota", "corolla-cross", "Corolla Cross", "C-SUV", nesiller=[
        _nesil("corolla-cross-1", "Corolla Cross", 2022, ["suv"], [
            _e("toyota-corolla-cross-18hybrid-140", "1.8 Hybrid 140 hp", "2ZR", 140, "cvt"),
        ]),
    ]),
    _m(29, "toyota", "Toyota", "yaris", "Yaris", "B-Hatchback", nesiller=[
        _nesil("yaris-4", "Yaris (4. nesil)", 2020, ["hatchback"], [
            _e("toyota-yaris-4-15hybrid-116", "1.5 Hybrid 116 hp", "HYB15", 116, "cvt"),
            _e("toyota-yaris-4-15-125", "1.5 Benzin 125 hp", "M15A", 125, "cvt"),
        ]),
    ]),
    _m(30, "toyota", "Toyota", "yaris-cross", "Yaris Cross", "B-SUV", nesiller=[
        _nesil("yaris-cross-1", "Yaris Cross", 2021, ["suv"], [
            _e("toyota-yaris-cross-15hybrid-116", "1.5 Hybrid 116 hp", "HYB15", 116, "cvt"),
        ]),
    ]),
    _m(31, "toyota", "Toyota", "hilux", "Hilux", "Pick-up", nesiller=[
        _nesil("hilux-8", "Hilux (8. nesil)", 2015, ["suv"], [
            _e("toyota-hilux-8-24d4d-150", "2.4 D-4D 150 hp", "D4D24", 150, "otomatik"),
        ]),
    ]),

    # === 32–38: Volkswagen (+7) ===
    _m(32, "volkswagen", "Volkswagen", "passat", "Passat", "D-Sedan/Variant", nesiller=[
        _nesil("passat-b8", "Passat B8", 2015, ["sedan", "sw"], [
            _e("volkswagen-passat-b8-15tsi-150", "1.5 TSI 150 hp DSG", "TSI15", 150, "otomatik"),
            _e("volkswagen-passat-b8-16tdi-120", "1.6 TDI 120 hp DSG", "TDI16", 120, "otomatik"),
            _e("volkswagen-passat-b8-20tdi-150", "2.0 TDI 150 hp DSG", "TDI20", 150, "otomatik"),
        ], yil_bitis=2023),
    ]),
    _m(33, "volkswagen", "Volkswagen", "tiguan", "Tiguan", "C-SUV", nesiller=[
        _nesil("tiguan-2", "Tiguan (2. nesil)", 2016, ["suv"], [
            _e("volkswagen-tiguan-2-15tsi-150", "1.5 TSI 150 hp DSG", "TSI15", 150, "otomatik"),
            _e("volkswagen-tiguan-2-20tdi-150", "2.0 TDI 150 hp DSG", "TDI20", 150, "otomatik"),
        ], yil_bitis=2024),
    ]),
    _m(34, "volkswagen", "Volkswagen", "t-roc", "T-Roc", "B-SUV", nesiller=[
        _nesil("t-roc-1", "T-Roc", 2018, ["suv"], [
            _e("volkswagen-t-roc-15tsi-150", "1.5 TSI 150 hp DSG", "TSI15", 150, "otomatik"),
        ]),
    ]),
    _m(35, "volkswagen", "Volkswagen", "taigo", "Taigo", "B-SUV", nesiller=[
        _nesil("taigo-1", "Taigo", 2021, ["suv"], [
            _e("volkswagen-taigo-10tsi-110", "1.0 TSI 110 hp DSG", "TSI10", 110, "otomatik"),
            _e("volkswagen-taigo-15tsi-150", "1.5 TSI 150 hp DSG", "TSI15", 150, "otomatik"),
        ]),
    ]),
    _m(36, "volkswagen", "Volkswagen", "t-cross", "T-Cross", "B-SUV", nesiller=[
        _nesil("t-cross-1", "T-Cross", 2019, ["suv"], [
            _e("volkswagen-t-cross-10tsi-110", "1.0 TSI 110 hp DSG", "TSI10", 110, "otomatik"),
        ]),
    ]),
    _m(37, "volkswagen", "Volkswagen", "caddy", "Caddy", "Hafif Ticari", nesiller=[
        _nesil("caddy-5", "Caddy (5. nesil)", 2020, ["sw"], [
            _e("volkswagen-caddy-5-20tdi-122", "2.0 TDI 122 hp DSG", "TDI20", 122, "otomatik"),
        ]),
    ]),
    _m(38, "volkswagen", "Volkswagen", "jetta", "Jetta", "C-Sedan", gor3a_model="jetta-vento-bora", nesiller=[
        _nesil("jetta-6", "Jetta (6. nesil)", 2011, ["sedan"], [
            _e("volkswagen-jetta-6-16tdi-105", "1.6 TDI 105 hp", "TDI16", 105, "manuel"),
            _e("volkswagen-jetta-6-12tsi-105", "1.2 TSI 105 hp", "TSI12", 105, "manuel"),
            _e("volkswagen-jetta-6-14tsi-122", "1.4 TSI 122 hp", "TSI14", 122, "otomatik"),
        ], yil_bitis=2018),
    ]),

    # === 39–46: Ford (+8) ===
    _m(39, "ford", "Ford", "tourneo-courier", "Tourneo Courier", "Hafif Ticari", gor3a_model="tourneo", nesiller=[
        _nesil("tourneo-courier-2", "Tourneo Courier (2. nesil)", 2023, ["sw"], [
            _e("ford-tourneo-courier-2-10ecoboost-125", "1.0 EcoBoost 125 hp", "ECOBOOST10", 125, "manuel"),
            _e("ford-tourneo-courier-2-15ecoblue-100", "1.5 EcoBlue 100 hp", "TDCI15", 100, "manuel"),
        ]),
        _nesil("tourneo-courier-1", "Tourneo Courier (1. nesil)", 2014, ["sw"], [
            _e("ford-tourneo-courier-1-15tdci-95", "1.5 TDCi 95 hp", "TDCI15", 95, "manuel"),
        ], yil_bitis=2023),
    ]),
    _m(40, "ford", "Ford", "focus", "Focus", "C-Sedan/HB/SW", gor3a_model="focus-us", nesiller=[
        _nesil("focus-4", "Focus (4. nesil)", 2018, ["sedan", "hatchback", "sw"], [
            _e("ford-focus-4-15ecoblue-120", "1.5 EcoBlue 120 hp", "TDCI15", 120, "otomatik"),
            _e("ford-focus-4-10ecoboost-125", "1.0 EcoBoost 125 hp", "ECOBOOST10", 125, "otomatik"),
            _e("ford-focus-4-15tivct-123", "1.5 Ti-VCT 123 hp", "TIVCT15", 123, "otomatik"),
        ]),
    ]),
    _m(41, "ford", "Ford", "puma", "Puma", "B-SUV", nesiller=[
        _nesil("puma-2", "Puma", 2020, ["suv"], [
            _e("ford-puma-2-10ecoboost-125", "1.0 EcoBoost Hybrid 125 hp", "ECOBOOST10", 125, "otomatik"),
            _e("ford-puma-2-10ecoboost-155", "1.0 EcoBoost Hybrid 155 hp", "ECOBOOST10", 155, "otomatik"),
        ]),
    ]),
    _m(42, "ford", "Ford", "kuga", "Kuga", "C-SUV", nesiller=[
        _nesil("kuga-3", "Kuga (3. nesil)", 2020, ["suv"], [
            _e("ford-kuga-3-15ecoboost-150", "1.5 EcoBoost 150 hp", "ECOBOOST15", 150, "otomatik"),
            _e("ford-kuga-3-15ecoblue-120", "1.5 EcoBlue 120 hp", "TDCI15", 120, "otomatik"),
        ]),
    ]),
    _m(43, "ford", "Ford", "fiesta", "Fiesta", "B-Hatchback", nesiller=[
        _nesil("fiesta-7", "Fiesta (7. nesil)", 2017, ["hatchback"], [
            _e("ford-fiesta-7-10ecoboost-100", "1.0 EcoBoost 100 hp", "ECOBOOST10", 100, "otomatik"),
            _e("ford-fiesta-7-15tdci-85", "1.5 TDCi 85 hp", "TDCI15", 85, "manuel"),
        ], yil_bitis=2023),
    ]),
    _m(44, "ford", "Ford", "tourneo-connect", "Tourneo Connect", "Hafif Ticari", gor3a_model="transit-connect", nesiller=[
        _nesil("tourneo-connect-3", "Tourneo Connect (3. nesil)", 2022, ["sw"], [
            _e("ford-tourneo-connect-3-20ecoblue-122", "2.0 EcoBlue 122 hp", "ECOBLUE20", 122, "otomatik"),
        ]),
    ]),
    _m(45, "ford", "Ford", "transit-custom", "Transit Custom", "Ticari Van", nesiller=[
        _nesil("transit-custom-2", "Transit Custom", 2018, ["sw"], [
            _e("ford-transit-custom-20ecoblue-130", "2.0 EcoBlue 130 hp", "ECOBLUE20", 130, "manuel"),
        ]),
    ]),
    _m(46, "ford", "Ford", "transit", "Transit", "Ticari Van/Kamyonet", gor3a_model="transit-custom", nesiller=[
        _nesil("transit-8", "Transit", 2019, ["sw"], [
            _e("ford-transit-20ecoblue-170", "2.0 EcoBlue 170 hp", "ECOBLUE20", 170, "manuel"),
        ]),
    ]),

    # === 47–52: Hyundai (+6) ===
    _m(47, "hyundai", "Hyundai", "bayon", "Bayon", "B-SUV", nesiller=[
        _nesil("bayon-1", "Bayon", 2021, ["suv"], [
            _e("hyundai-bayon-14mpi-100", "1.4 MPi 100 hp", "MPI14", 100, "otomatik"),
            _e("hyundai-bayon-10tgdi-100", "1.0 T-GDi 100 hp DCT", "TGDI10", 100, "otomatik"),
        ]),
    ]),
    _m(48, "hyundai", "Hyundai", "tucson", "Tucson", "C-SUV", gor3a_model="ix35-tucson", nesiller=[
        _nesil("tucson-4", "Tucson (4. nesil)", 2021, ["suv"], [
            _e("hyundai-tucson-4-16tgdi-180", "1.6 T-GDi 180 hp DCT", "TGDI16", 180, "otomatik"),
            _e("hyundai-tucson-4-16crdi-136", "1.6 CRDi 136 hp DCT", "CRDI16", 136, "otomatik"),
            _e("hyundai-tucson-4-16hybrid-230", "1.6 T-GDi Hybrid 230 hp", "HYB16", 230, "otomatik"),
        ]),
    ]),
    _m(49, "hyundai", "Hyundai", "i10", "i10", "A-Hatchback", nesiller=[
        _nesil("i10-3", "i10 (3. nesil)", 2020, ["hatchback"], [
            _e("hyundai-i10-3-10mpi-67", "1.0 MPi 67 hp", "MPI10", 67, "manuel"),
            _e("hyundai-i10-3-12mpi-84", "1.2 MPi 84 hp AMT", "MPI12", 84, "otomatik"),
        ]),
    ]),
    _m(50, "hyundai", "Hyundai", "elantra", "Elantra", "C-Sedan", nesiller=[
        _nesil("elantra-7", "Elantra (7. nesil)", 2021, ["sedan"], [
            _e("hyundai-elantra-7-16mpi-123", "1.6 MPi 123 hp CVT", "MPI16", 123, "cvt"),
        ]),
    ]),
    _m(51, "hyundai", "Hyundai", "accent-blue", "Accent Blue", "B-Sedan", gor3a_model="accent", nesiller=[
        _nesil("accent-blue-4", "Accent Blue", 2011, ["sedan"], [
            _e("hyundai-accent-blue-16crdi-136", "1.6 CRDi 136 hp", "CRDI16", 136, "otomatik"),
            _e("hyundai-accent-blue-14mpi-100", "1.4 MPi 100 hp", "MPI14", 100, "otomatik"),
        ], yil_bitis=2018),
    ]),
    _m(52, "hyundai", "Hyundai", "ioniq-5", "IONIQ 5", "C-SUV (Elektrikli)", ev_marka="hyundai", ev_model="ioniq_5", nesiller=[
        _nesil("ioniq-5-1", "IONIQ 5", 2022, ["suv"], [
            _e("hyundai-ioniq-5-170", "Elektrikli 170 hp (Standart)", "EV", 170, "otomatik"),
            _e("hyundai-ioniq-5-229", "Elektrikli 229 hp (Uzun Menzil)", "EV", 229, "otomatik"),
        ]),
    ]),

    # === 53–58: Peugeot (+6) ===
    _m(53, "peugeot", "Peugeot", "3008", "3008", "C-SUV", nesiller=[
        _nesil("3008-2", "3008 (2. nesil)", 2017, ["suv"], [
            _e("peugeot-3008-2-15hdi-130", "1.5 BlueHDi 130 hp EAT8", "DV5", 130, "otomatik"),
            _e("peugeot-3008-2-12pt-130", "1.2 PureTech 130 hp EAT8", "EB2", 130, "otomatik"),
        ]),
    ]),
    _m(54, "peugeot", "Peugeot", "408", "408", "C-Fastback/SUV", nesiller=[
        _nesil("408-1", "408", 2023, ["suv"], [
            _e("peugeot-408-12pt-130", "1.2 PureTech 130 hp EAT8", "EB2", 130, "otomatik"),
        ]),
    ]),
    _m(55, "peugeot", "Peugeot", "208", "208", "B-Hatchback", nesiller=[
        _nesil("208-2", "208 (2. nesil)", 2020, ["hatchback"], [
            _e("peugeot-208-2-12pt-100", "1.2 PureTech 100 hp EAT8", "EB2", 100, "otomatik"),
            _e("peugeot-208-2-12pt-75", "1.2 PureTech 75 hp", "EB2", 75, "manuel"),
        ]),
    ]),
    _m(56, "peugeot", "Peugeot", "308", "308", "C-Hatchback", nesiller=[
        _nesil("308-3", "308 (3. nesil)", 2022, ["hatchback"], [
            _e("peugeot-308-3-12pt-130", "1.2 PureTech 130 hp EAT8", "EB2", 130, "otomatik"),
        ]),
    ]),
    _m(57, "peugeot", "Peugeot", "rifter", "Rifter", "Hafif Ticari", nesiller=[
        _nesil("rifter-1", "Rifter", 2019, ["sw"], [
            _e("peugeot-rifter-15hdi-130", "1.5 BlueHDi 130 hp EAT8", "DV5", 130, "otomatik"),
            _e("peugeot-rifter-15hdi-100", "1.5 BlueHDi 100 hp", "DV5", 100, "manuel"),
        ]),
    ]),
    _m(58, "peugeot", "Peugeot", "301", "301", "B-Sedan", nesiller=[
        _nesil("301-1", "301", 2013, ["sedan"], [
            _e("peugeot-301-15hdi-100", "1.5 BlueHDi 100 hp", "DV5", 100, "manuel"),
            _e("peugeot-301-16hdi-92", "1.6 HDi 92 hp", "DV6", 92, "manuel"),
        ], yil_bitis=2023),
    ]),

    # === 59–63: Opel (+5) ===
    _m(59, "opel", "Opel", "mokka", "Mokka", "B-SUV", nesiller=[
        _nesil("mokka-b", "Mokka B", 2021, ["suv"], [
            _e("opel-mokka-b-12t-130", "1.2 Turbo 130 hp AT8", "EB2", 130, "otomatik"),
        ]),
    ]),
    _m(60, "opel", "Opel", "crossland", "Crossland", "B-SUV", nesiller=[
        _nesil("crossland-1", "Crossland", 2017, ["suv"], [
            _e("opel-crossland-12t-130", "1.2 Turbo 130 hp AT6", "EB2", 130, "otomatik"),
            _e("opel-crossland-15d-110", "1.5 Dizel 110 hp", "DV5", 110, "manuel"),
        ]),
    ]),
    _m(61, "opel", "Opel", "astra", "Astra", "C-Hatchback", nesiller=[
        _nesil("astra-l", "Astra L", 2022, ["hatchback"], [
            _e("opel-astra-l-12t-130", "1.2 Turbo 130 hp AT8", "EB2", 130, "otomatik"),
            _e("opel-astra-l-15d-130", "1.5 Dizel 130 hp AT8", "DV5", 130, "otomatik"),
        ]),
        _nesil("astra-j", "Astra J", 2010, ["sedan", "hatchback"], [
            _e("opel-astra-j-14t-140", "1.4 Turbo 140 hp", "A14NET", 140, "otomatik"),
            _e("opel-astra-j-16cdti-136", "1.6 CDTI 136 hp", "B16DT", 136, "otomatik"),
        ], yil_bitis=2021),
    ]),
    _m(62, "opel", "Opel", "grandland", "Grandland", "C-SUV", nesiller=[
        _nesil("grandland-1", "Grandland", 2018, ["suv"], [
            _e("opel-grandland-12t-130", "1.2 Turbo 130 hp AT8", "EB2", 130, "otomatik"),
            _e("opel-grandland-15d-130", "1.5 Dizel 130 hp AT8", "DV5", 130, "otomatik"),
        ]),
    ]),
    _m(63, "opel", "Opel", "combo", "Combo", "Hafif Ticari", nesiller=[
        _nesil("combo-e", "Combo Life", 2019, ["sw"], [
            _e("opel-combo-e-15d-130", "1.5 Dizel 130 hp AT8", "DV5", 130, "otomatik"),
            _e("opel-combo-e-15d-102", "1.5 Dizel 102 hp", "DV5", 102, "manuel"),
        ]),
    ]),

    # === 64–69: Citroën (+6) ===
    _m(64, "citroen", "Citroën", "c4-x", "C4 X", "C-Fastback", gor3a_model="citroen-c4", nesiller=[
        _nesil("c4-x-1", "C4 X", 2023, ["sedan"], [
            _e("citroen-c4x-12pt-130", "1.2 PureTech 130 hp EAT8", "EB2", 130, "otomatik"),
            _e("citroen-c4x-15hdi-130", "1.5 BlueHDi 130 hp EAT8", "DV5", 130, "otomatik"),
        ]),
    ]),
    _m(65, "citroen", "Citroën", "c4", "C4", "C-Hatchback", gor3a_model="citroen-c4", nesiller=[
        _nesil("c4-3", "C4 (3. nesil)", 2021, ["hatchback"], [
            _e("citroen-c4-3-12pt-130", "1.2 PureTech 130 hp EAT8", "EB2", 130, "otomatik"),
            _e("citroen-c4-3-15hdi-130", "1.5 BlueHDi 130 hp EAT8", "DV5", 130, "otomatik"),
        ]),
    ]),
    _m(66, "citroen", "Citroën", "c3", "C3", "B-Hatchback", gor3a_model="citroen-c3", nesiller=[
        _nesil("c3-3", "C3 (3. nesil)", 2017, ["hatchback"], [
            _e("citroen-c3-3-12pt-110", "1.2 PureTech 110 hp EAT6", "EB2", 110, "otomatik"),
            _e("citroen-c3-3-12pt-83", "1.2 PureTech 83 hp", "EB2", 83, "manuel"),
        ]),
    ]),
    _m(67, "citroen", "Citroën", "c5-aircross", "C5 Aircross", "C-SUV", gor3a_model="citroen-c5-aircross", nesiller=[
        _nesil("c5-aircross-1", "C5 Aircross", 2019, ["suv"], [
            _e("citroen-c5-aircross-15hdi-130", "1.5 BlueHDi 130 hp EAT8", "DV5", 130, "otomatik"),
        ]),
    ]),
    _m(68, "citroen", "Citroën", "berlingo", "Berlingo", "Hafif Ticari", gor3a_model="citroen-berlingo", nesiller=[
        _nesil("berlingo-3", "Berlingo (3. nesil)", 2019, ["sw"], [
            _e("citroen-berlingo-3-15hdi-130", "1.5 BlueHDi 130 hp EAT8", "DV5", 130, "otomatik"),
            _e("citroen-berlingo-3-15hdi-100", "1.5 BlueHDi 100 hp", "DV5", 100, "manuel"),
        ]),
    ]),
    _m(69, "citroen", "Citroën", "c-elysee", "C-Elysée", "B-Sedan", gor3a_model="citroen-c-elysee", nesiller=[
        _nesil("c-elysee-1", "C-Elysée", 2013, ["sedan"], [
            _e("citroen-c-elysee-15hdi-100", "1.5 BlueHDi 100 hp", "DV5", 100, "manuel"),
            _e("citroen-c-elysee-16hdi-92", "1.6 HDi 92 hp", "DV6", 92, "manuel"),
        ], yil_bitis=2023),
    ]),

    # === 70–71: Dacia (+2) ===
    _m(70, "dacia", "Dacia", "jogger", "Jogger", "C-MPV/SW", nesiller=[
        _nesil("jogger-1", "Jogger", 2022, ["sw"], [
            _e("dacia-jogger-10ecog-100", "1.0 ECO-G 100 hp LPG", "ECOLPG10", 100, "manuel"),
            _e("dacia-jogger-10tce-110", "1.0 TCe 110 hp", "H4D", 110, "manuel"),
        ]),
    ]),
    _m(71, "dacia", "Dacia", "lodgy", "Lodgy", "C-MPV", nesiller=[
        _nesil("lodgy-1", "Lodgy", 2012, ["sw"], [
            _e("dacia-lodgy-15dci-110", "1.5 dCi 110 hp", "K9K", 110, "manuel"),
        ], yil_bitis=2022),
    ]),

    # === 72–74: Chery (+3) ===
    _m(72, "chery", "Chery", "tiggo-7-pro", "Tiggo 7 Pro", "C-SUV", gor3a_model="tiggo-7", nesiller=[
        _nesil("tiggo-7-pro-1", "Tiggo 7 Pro", 2023, ["suv"], [
            _e("chery-tiggo-7-pro-16tgdi-183", "1.6 TGDI 183 hp DCT", "ACT16", 183, "otomatik"),
        ]),
    ]),
    _m(73, "chery", "Chery", "tiggo-8-pro", "Tiggo 8 Pro", "D-SUV", gor3a_model="tiggo-8", nesiller=[
        _nesil("tiggo-8-pro-1", "Tiggo 8 Pro", 2023, ["suv"], [
            _e("chery-tiggo-8-pro-16tgdi-183", "1.6 TGDI 183 hp DCT", "ACT16", 183, "otomatik"),
        ]),
    ]),
    _m(74, "chery", "Chery", "omoda-5", "Omoda 5", "C-SUV", nesiller=[
        _nesil("omoda-5-1", "Omoda 5", 2023, ["suv"], [
            _e("chery-omoda-5-16tgdi-183", "1.6 TGDI 183 hp DCT", "ACT16", 183, "otomatik"),
        ]),
    ]),

    # === 75–79: Škoda (+5) ===
    _m(75, "skoda", "Škoda", "octavia", "Octavia", "C-Sedan/Combi", gor3a_model="skoda-octavia", nesiller=[
        _nesil("octavia-4", "Octavia (4. nesil)", 2020, ["sedan", "sw"], [
            _e("skoda-octavia-4-10etsi-110", "1.0 e-TEC 110 hp DSG", "TSI10", 110, "otomatik"),
            _e("skoda-octavia-4-15etsi-150", "1.5 e-TEC 150 hp DSG", "TSI15", 150, "otomatik"),
        ]),
    ]),
    _m(76, "skoda", "Škoda", "superb", "Superb", "D-Sedan/Combi", gor3a_model="skoda-superb", nesiller=[
        _nesil("superb-3", "Superb (3. nesil)", 2015, ["sedan", "sw"], [
            _e("skoda-superb-3-15tsi-150", "1.5 TSI 150 hp DSG", "TSI15", 150, "otomatik"),
            _e("skoda-superb-3-16tdi-120", "1.6 TDI 120 hp DSG", "TDI16", 120, "otomatik"),
        ], yil_bitis=2024),
    ]),
    _m(77, "skoda", "Škoda", "kamiq", "Kamiq", "B-SUV", gor3a_model="skoda-kamiq", nesiller=[
        _nesil("kamiq-1", "Kamiq", 2020, ["suv"], [
            _e("skoda-kamiq-10tsi-110", "1.0 TSI 110 hp DSG", "TSI10", 110, "otomatik"),
            _e("skoda-kamiq-15tsi-150", "1.5 TSI 150 hp DSG", "TSI15", 150, "otomatik"),
        ]),
    ]),
    _m(78, "skoda", "Škoda", "karoq", "Karoq", "C-SUV", gor3a_model="skoda-karoq", nesiller=[
        _nesil("karoq-1", "Karoq", 2018, ["suv"], [
            _e("skoda-karoq-15tsi-150", "1.5 TSI 150 hp DSG", "TSI15", 150, "otomatik"),
        ]),
    ]),
    _m(79, "skoda", "Škoda", "scala", "Scala", "C-Hatchback", gor3a_model="skoda-scala", nesiller=[
        _nesil("scala-1", "Scala", 2019, ["hatchback"], [
            _e("skoda-scala-10tsi-110", "1.0 TSI 110 hp DSG", "TSI10", 110, "otomatik"),
        ]),
    ]),

    # === 80–83: Kia (+4) ===
    _m(80, "kia", "Kia", "sportage", "Sportage", "C-SUV", nesiller=[
        _nesil("sportage-5", "Sportage (5. nesil)", 2022, ["suv"], [
            _e("kia-sportage-5-16tgdi-150", "1.6 T-GDi Mild Hybrid 150 hp", "TGDI16", 150, "otomatik"),
            _e("kia-sportage-5-16crdi-136", "1.6 CRDi 136 hp", "CRDI16", 136, "otomatik"),
        ]),
    ]),
    _m(81, "kia", "Kia", "stonic", "Stonic", "B-SUV", nesiller=[
        _nesil("stonic-1", "Stonic", 2018, ["suv"], [
            _e("kia-stonic-14mpi-100", "1.4 MPi 100 hp", "MPI14", 100, "otomatik"),
            _e("kia-stonic-10tgdi-100", "1.0 T-GDi 100 hp DCT", "TGDI10", 100, "otomatik"),
        ]),
    ]),
    _m(82, "kia", "Kia", "picanto", "Picanto", "A-Hatchback", nesiller=[
        _nesil("picanto-3", "Picanto (3. nesil)", 2017, ["hatchback"], [
            _e("kia-picanto-3-10mpi-67", "1.0 MPi 67 hp AMT", "MPI10", 67, "otomatik"),
            _e("kia-picanto-3-12mpi-84", "1.2 MPi 84 hp AMT", "MPI12", 84, "otomatik"),
        ]),
    ]),
    _m(83, "kia", "Kia", "ceed", "Ceed", "C-Hatchback", nesiller=[
        _nesil("ceed-3", "Ceed (3. nesil)", 2019, ["hatchback", "sw"], [
            _e("kia-ceed-3-10tgdi-120", "1.0 T-GDi 120 hp DCT", "TGDI10", 120, "otomatik"),
            _e("kia-ceed-3-15tgdi-160", "1.5 T-GDi Mild Hybrid 160 hp", "TGDI16", 160, "otomatik"),
        ]),
    ]),

    # === 84–86: Nissan (+3) ===
    _m(84, "nissan", "Nissan", "qashqai", "Qashqai", "C-SUV", nesiller=[
        _nesil("qashqai-3", "Qashqai (3. nesil)", 2021, ["suv"], [
            _e("nissan-qashqai-3-13digt-158", "1.3 DIG-T Mild Hybrid 158 hp", "DIGT13", 158, "cvt"),
            _e("nissan-qashqai-3-15epower-190", "1.5 e-POWER 190 hp", "EPOWER15", 190, "otomatik"),
        ]),
        _nesil("qashqai-2", "Qashqai (2. nesil)", 2014, ["suv"], [
            _e("nissan-qashqai-2-15dci-115", "1.5 dCi 115 hp", "K9K", 115, "otomatik"),
            _e("nissan-qashqai-2-16dci-130", "1.6 dCi 130 hp", "R9M", 130, "cvt"),
        ], yil_bitis=2021),
    ]),
    _m(85, "nissan", "Nissan", "juke", "Juke", "B-SUV", nesiller=[
        _nesil("juke-2", "Juke (2. nesil)", 2020, ["suv"], [
            _e("nissan-juke-2-10digt-114", "1.0 DIG-T 114 hp DCT", "DIGT10", 114, "otomatik"),
        ]),
    ]),
    _m(86, "nissan", "Nissan", "x-trail", "X-Trail", "D-SUV", nesiller=[
        _nesil("x-trail-4", "X-Trail (4. nesil)", 2022, ["suv"], [
            _e("nissan-x-trail-4-15epower-204", "1.5 e-POWER 204 hp", "EPOWER15", 204, "otomatik"),
        ]),
    ]),

    # === 87–88: Honda (+2) ===
    _m(87, "honda", "Honda", "city", "City", "B-Sedan", gor3a_model="jazz-city", nesiller=[
        _nesil("city-5", "City", 2021, ["sedan"], [
            _e("honda-city-5-15ivtec-121", "1.5 i-VTEC 121 hp CVT", "L15Z", 121, "cvt"),
        ]),
    ]),
    _m(88, "honda", "Honda", "hr-v", "HR-V", "B-SUV", nesiller=[
        _nesil("hr-v-3", "HR-V e:HEV", 2022, ["suv"], [
            _e("honda-hr-v-3-15ehev-131", "1.5 e:HEV Hybrid 131 hp", "L15HEV", 131, "cvt"),
        ]),
    ]),

    # === 89–90: BYD (+2) ===
    _m(89, "byd", "BYD", "seal-u", "SEAL U", "C-SUV (Elektrikli / DM-i)", gor3a_model="sealion-7", ev_marka="byd", ev_model="song_plus", nesiller=[
        _nesil("seal-u-1", "SEAL U", 2024, ["suv"], [
            _e("byd-seal-u-ev-218", "EV Design 218 hp", "EV", 218, "otomatik"),
            _e("byd-seal-u-dmi-218", "DM-i Plug-in Hybrid 218 hp", "PHEV15", 218, "otomatik"),
        ]),
    ]),
    _m(90, "byd", "BYD", "atto-3", "ATTO 3", "C-SUV (Elektrikli)", ev_marka="byd", ev_model="yuan_plus", nesiller=[
        _nesil("atto-3-1", "ATTO 3", 2023, ["suv"], [
            _e("byd-atto-3-ev-204", "Elektrikli 204 hp", "EV", 204, "otomatik"),
        ]),
    ]),

    # === 91: Tesla (+1) ===
    _m(91, "tesla", "Tesla", "model-y", "Model Y", "D-SUV (Elektrikli)", ev_marka="tesla", ev_model="model_y", nesiller=[
        _nesil("model-y-1", "Model Y", 2023, ["suv"], [
            _e("tesla-model-y-rwd-299", "RWD (Standart Menzil)", "EV", 299, "otomatik"),
            _e("tesla-model-y-lr-awd-514", "Long Range AWD", "EV", 514, "otomatik"),
        ]),
    ]),

    # === 92–93: MG (+2) ===
    _m(92, "mg", "MG", "hs", "HS", "C-SUV", nesiller=[
        _nesil("hs-1", "HS", 2021, ["suv"], [
            _e("mg-hs-15t-162", "1.5 Turbo 162 hp DCT", "PT15T", 162, "otomatik"),
        ]),
    ]),
    _m(93, "mg", "MG", "mg4", "MG4 Electric", "C-Hatchback (Elektrikli)", gor3a_model="mg-4", ev_marka="mg", ev_model="mg4", nesiller=[
        _nesil("mg4-1", "MG4 Electric", 2023, ["hatchback"], [
            _e("mg-mg4-204", "Comfort / Luxury 204 hp", "EV", 204, "otomatik"),
        ]),
    ]),

    # === 94–95: SEAT (+2) ===
    _m(94, "seat", "SEAT", "leon", "Leon", "C-Hatchback", nesiller=[
        _nesil("leon-4", "Leon (4. nesil)", 2020, ["hatchback"], [
            _e("seat-leon-4-10etsi-110", "1.0 eTSI 110 hp DSG", "TSI10", 110, "otomatik"),
            _e("seat-leon-4-15etsi-150", "1.5 eTSI 150 hp DSG", "TSI15", 150, "otomatik"),
        ]),
    ]),
    _m(95, "seat", "SEAT", "arona", "Arona", "B-SUV", nesiller=[
        _nesil("arona-1", "Arona", 2018, ["suv"], [
            _e("seat-arona-10tsi-110", "1.0 TSI 110 hp DSG", "TSI10", 110, "otomatik"),
        ]),
    ]),

    # === 96: CUPRA (+1) ===
    _m(96, "cupra", "CUPRA", "formentor", "Formentor", "C-SUV", nesiller=[
        _nesil("formentor-1", "Formentor", 2021, ["suv"], [
            _e("cupra-formentor-15tsi-150", "1.5 TSI 150 hp DSG", "TSI15", 150, "otomatik"),
        ]),
    ]),

    # === 97: Mercedes-Benz (+1) ===
    _m(97, "mercedes-benz", "Mercedes-Benz", "c-serisi", "C-Serisi", "D-Sedan", gor3a_model="mercedes-benz-c-klasse", nesiller=[
        _nesil("c-serisi-w206", "C-Serisi (W206)", 2021, ["sedan"], [
            _e("mercedes-c200-w206-15t-204", "C 200 4MATIC 204 hp", "M264", 204, "otomatik"),
        ]),
    ]),

    # === 98–99: BMW (+2) ===
    _m(98, "bmw", "BMW", "3-serisi", "3 Serisi", "D-Sedan", gor3a_model="3-series", nesiller=[
        _nesil("3-serisi-g20", "3 Serisi (G20)", 2019, ["sedan"], [
            _e("bmw-320i-g20-16t-170", "320i 1.6 Turbo 170 hp", "B48T16", 170, "otomatik"),
            _e("bmw-320d-g20-20d-190", "320d 2.0 Dizel 190 hp", "B47", 190, "otomatik"),
        ]),
    ]),
    _m(99, "bmw", "BMW", "5-serisi", "5 Serisi", "E-Sedan", gor3a_model="5-series", nesiller=[
        _nesil("5-serisi-g30", "5 Serisi (G30)", 2017, ["sedan"], [
            _e("bmw-520i-g30-16t-170", "520i 1.6 Turbo 170 hp", "B48T16", 170, "otomatik"),
        ], yil_bitis=2023),
    ]),

    # === 100: Audi (+1) veya Suzuki (+1) — ikisini de kapsamak için toplamı 100'de tutalım ===
    # Not: Suzuki Vitara / Audi A3 — Audi A3 Türkiye filo ve C-premium lideri olduğu için 100. sırada.
    _m(100, "audi", "Audi", "a3", "A3", "C-Sedan/Sportback", nesiller=[
        _nesil("a3-8y", "A3 (8Y)", 2020, ["sedan", "hatchback"], [
            _e("audi-a3-8y-35tfsi-150", "35 TFSI 1.5 150 hp S tronic", "TSI15", 150, "otomatik"),
        ]),
    ]),
]

assert len(TURKIYE_ILK_100) == 100, f"Beklenen 100, bulunan {len(TURKIYE_ILK_100)}"
assert len({(x["marka_slug"], x["model_slug"]) for x in TURKIYE_ILK_100}) == 100
