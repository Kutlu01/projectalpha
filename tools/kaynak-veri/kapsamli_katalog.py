#!/usr/bin/env python3
"""Tüm Türkiye pazarı markaları için kapsamlı, kanonik araç veritabanı derleyicisi.

gor3a/vehicle-makes-models, open-ev-data ve Türkiye ticari/bölgesel model kataloğunu
birleştirir; çift/İngilizce-Almanca/kasa-ayrımlı kayıtları tek kanonik model altında
toplar ve `content/araclar.yaml` ile `otomotiv_kaynak.sqlite` (`marka_model_katalogu`)
tablolarını günceller.

Kurallar:
- Mevcut `content/araclar.yaml` içindeki 54 `motor_aileleri` kodu ve mevcut 189 motor
  slug'ı AYNEN korunur; bu sayede onaylı rehberlerin kapsamı bozulmaz.
- 1996 öncesi nesiller, konseptler ve yarış araçları elenir.
- Aynı modelin birden çok nesli varsa en yeni olmayan her nesle `yil_bitis` konur.
"""

from __future__ import annotations

import copy
import json
import re
import sqlite3
import sys
import unicodedata
import zipfile
from pathlib import Path
from typing import Any

import yaml

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

KOK_DIZIN = Path(__file__).resolve().parent
REPO_KOKU = KOK_DIZIN.parents[1]
CACHE_DIZIN = KOK_DIZIN / ".cache"
DB_YOLU = KOK_DIZIN / "otomotiv_kaynak.sqlite"
ARACLAR_YAML = REPO_KOKU / "content" / "araclar.yaml"

GOR3A_KAYNAK = "https://github.com/gor3a/vehicle-makes-models (ODbL-1.0)"
OPENEV_KAYNAK = "https://github.com/open-ev-data/open-ev-data-dataset (CDLA-Permissive-2.0)"

TR_HARF = str.maketrans({
    "ç": "c", "Ç": "c",
    "ğ": "g", "Ğ": "g",
    "ı": "i", "İ": "i",
    "ö": "o", "Ö": "o",
    "ş": "s", "Ş": "s",
    "ü": "u", "Ü": "u",
})

# Türkiye pazarı kapsamdaki tüm markalar (sıra önceliğine göre)
KAPSAMLI_MARKALAR: list[tuple[str, str]] = [
    ("renault", "Renault"),
    ("fiat", "Fiat"),
    ("toyota", "Toyota"),
    ("volkswagen", "Volkswagen"),
    ("hyundai", "Hyundai"),
    ("dacia", "Dacia"),
    ("opel", "Opel"),
    ("peugeot", "Peugeot"),
    ("honda", "Honda"),
    ("ford", "Ford"),
    ("citroen", "Citroën"),
    ("togg", "Togg"),
    ("chery", "Chery"),
    ("skoda", "Škoda"),
    ("kia", "Kia"),
    ("nissan", "Nissan"),
    ("byd", "BYD"),
    ("tesla", "Tesla"),
    ("mg", "MG"),
    ("seat", "SEAT"),
    ("cupra", "CUPRA"),
    ("mercedes-benz", "Mercedes-Benz"),
    ("bmw", "BMW"),
    ("audi", "Audi"),
    ("volvo", "Volvo"),
    ("suzuki", "Suzuki"),
    ("chevrolet", "Chevrolet"),
    ("mazda", "Mazda"),
    ("subaru", "Subaru"),
    ("mitsubishi", "Mitsubishi"),
    ("mini", "MINI"),
    ("land-rover", "Land Rover"),
    ("jeep", "Jeep"),
    ("alfa-romeo", "Alfa Romeo"),
    ("ds", "DS Automobiles"),
    ("porsche", "Porsche"),
    ("lexus", "Lexus"),
    ("kgm", "KGM / SsangYong"),
    ("jaguar", "Jaguar"),
    ("smart", "smart"),
    ("isuzu", "Isuzu"),
    ("iveco", "Iveco"),
    ("maserati", "Maserati"),
    ("daihatsu", "Daihatsu"),
    ("jaecoo", "Jaecoo"),
    ("skywell", "Skywell"),
    ("leapmotor", "Leapmotor"),
]

ZIP_MARKA_ESLEME = {"ssangyong": "kgm"}

# Konsept, yarış ve Türkiye'de bulunmayan egzotik/ABD modellerini ele
HARIC_PARCALAR = (
    "concept", "nuvolari", "clk gtr", "slr mclaren", "sls amg", "mc 12", "mc12",
    "pullman", "maybach", "monogram", "dtm edition", "cs ", " gts", "gtr",
    "r8 gt", "cupra r", "sportcoupe amg", "silverado", "suburban", "tahoe",
    "avalanche", "escalade", "f-150", "expedition", "excursion", "econovan",
    "crown victoria", "flex", "freestar", "freestyle", "five hundred",
    "contour", "ranger raptor", "4runner", "avalon", "sequoia", "sienna",
    "tacoma", "tundra", "venza", "highlander", "solara", "matrix", "paseo",
    "alphard", "aqua", "agya", "century", "etios", "innova", "mirai",
    "altima", "armada", "frontier", "maxima", "murano", "pathfinder", "quest",
    "rogue", "sentra", "titan", "xterra", "sakura", "elgrand", "platina",
    "odyssey", "pilot", "passport", "ridgeline", "element", "clarity", "accord crosstour",
    "palisade", "santa cruz", "nexo", "equus", "azera", "grandeur", "venue",
    "veloster", "mistra", "borrego", "mohave", "carnival", "sedona", "telluride",
    "k9", "k7", "opirus", "amanti", "tasman", "syros", "alaskan", "duster oroch",
    "kardian", "kiger", "kwid", "niagara", "pulse", "triber", "filante", "boreal",
    "kushaq", "kylaq", "slavia", "peaq", "epiq", "taos", "atlas", "nivus", "routan",
    "lavida", "ameo", "gol ", "pointer", "xl1", "z8", "i8", "ix5", "gladiator",
    "wagoneer", "commander", "liberty", "agile", "celta", "cobalt", "colorado",
    "corvette", "equinox", "express", "hhr", "impala", "malibu", "monte carlo",
    "onix", "prisma", "s-10", "sonic", "ssr", "traverse", "uplander", "venture",
    "aerio", "apv", "equator", "ertiga", "forenza", "reno", "verona", "xl7",
    "ascender", "axiom", "i-series", "mu-7", "trooper", "baja", "ascent",
    "endeavor", "galant", "mirage", "monterey", "sintra", "catera", "rocks-e",
    "city k-ze", "twizy", "wind", "hoggar", "ion", "c-zero", "c-crosser",
    "e-mehari", "pluriel", "saxo", "evasion", "xm", "zx", "405", "605", "806",
    "biante", "bt-50", "cx-50", "cx-7", "cx-9", "mx-30", "premacy", "tribute",
    "em90", "chairman", "rodius", "gt2 stradale", "mcpura", "ayla", "trevis", "valera",
    "mille", "124", "126", "127", "128", "130", "131", "132", "850", "19 ", "fuego",
)

# Mevcut veya bölgesel özel modeller için marka+ham_model -> (kanonik_slug, kanonik_ad)
OZEL_MODEL_ESLEME: dict[tuple[str, str], tuple[str, str]] = {
    # Fiat / Renault bölgesel adlar
    ("fiat", "tipo"): ("egea", "Egea"),
    ("fiat", "tipo-cross"): ("egea", "Egea"),
    ("fiat", "tipo-station"): ("egea", "Egea"),
    ("fiat", "grande-punto-punto-evo"): ("punto", "Punto"),
    ("fiat", "punto"): ("punto", "Punto"),
    ("fiat", "albea-siena"): ("albea", "Albea"),
    ("fiat", "500-3-1"): ("500", "500"),
    ("fiat", "500-abarth"): ("500", "500"),
    ("fiat", "500e"): ("500", "500"),
    ("fiat", "500l-living"): ("500l", "500L"),
    ("fiat", "500l-trekking"): ("500l", "500L"),
    ("fiat", "500l-urban"): ("500l", "500L"),
    ("renault", "clio-symbol-thalia"): ("symbol", "Symbol"),
    ("renault", "clio-rs"): ("clio", "Clio"),
    ("renault", "twingo-rs"): ("twingo", "Twingo"),
    ("renault", "grand-scenic"): ("scenic", "Scenic"),
    ("renault", "scenic-xmod"): ("scenic", "Scenic"),
    ("renault", "grand-kangoo"): ("kangoo", "Kangoo"),
    ("renault", "logan"): ("taliant", "Taliant"),
    # Toyota
    ("toyota", "gr-yaris"): ("yaris", "Yaris"),
    ("toyota", "yaris-ts"): ("yaris", "Yaris"),
    ("toyota", "yaris-verso"): ("yaris", "Yaris"),
    ("toyota", "gr-corolla"): ("corolla", "Corolla"),
    ("toyota", "corolla-verso"): ("corolla", "Corolla"),
    ("toyota", "avensis-verso"): ("avensis", "Avensis"),
    ("toyota", "hilux-extra-cab"): ("hilux", "Hilux"),
    ("toyota", "land-cruiser-prado"): ("land-cruiser", "Land Cruiser"),
    ("toyota", "land-cruiser-v8-and-predecessors"): ("land-cruiser", "Land Cruiser"),
    # Volkswagen
    ("volkswagen", "jetta-vento-bora"): ("jetta", "Jetta"),
    ("volkswagen", "jetta-gli"): ("jetta", "Jetta"),
    ("volkswagen", "tiguan-allspace"): ("tiguan", "Tiguan"),
    ("volkswagen", "transporter-kombi"): ("transporter", "Transporter"),
    ("volkswagen", "cross-up"): ("up", "up!"),
    ("volkswagen", "e-up"): ("up", "up!"),
    ("volkswagen", "e-golf"): ("golf", "Golf"),
    ("volkswagen", "golf-sportsvan"): ("golf", "Golf"),
    ("volkswagen", "golf-plus"): ("golf", "Golf"),
    # Ford
    ("ford", "focus-us"): ("focus", "Focus"),
    ("ford", "focus-cc"): ("focus", "Focus"),
    ("ford", "focus-rs"): ("focus", "Focus"),
    ("ford", "focus-st"): ("focus", "Focus"),
    ("ford", "fiesta-st"): ("fiesta", "Fiesta"),
    ("ford", "puma-st"): ("puma", "Puma"),
    ("ford", "tourneo"): ("tourneo-courier", "Tourneo Courier"),
    ("ford", "e-tourneo"): ("tourneo-courier", "Tourneo Courier"),
    ("ford", "transit-connect"): ("tourneo-connect", "Tourneo Connect"),
    ("ford", "grand-c-max"): ("c-max", "C-MAX"),
    ("ford", "contour-mondeo"): ("mondeo", "Mondeo"),
    ("ford", "fusion-european"): ("fusion", "Fusion"),
    # Hyundai / Kia / Honda / Nissan / Suzuki
    ("hyundai", "ix35-tucson"): ("tucson", "Tucson"),
    ("hyundai", "accent"): ("accent-blue", "Accent / Accent Blue"),
    ("hyundai", "i20-active"): ("i20", "i20"),
    ("hyundai", "i20-n"): ("i20", "i20"),
    ("hyundai", "i30-n"): ("i30", "i30"),
    ("hyundai", "elantra-gt"): ("elantra", "Elantra"),
    ("hyundai", "elantra-n"): ("elantra", "Elantra"),
    ("hyundai", "kona-electric"): ("kona", "Kona"),
    ("hyundai", "kona-n"): ("kona", "Kona"),
    ("hyundai", "sonata-hybrid"): ("sonata", "Sonata"),
    ("hyundai", "i800-h-1"): ("starex-h1", "Starex / H-1"),
    ("hyundai", "coupe-tiburon"): ("coupe", "Coupe"),
    ("kia", "cee-d"): ("ceed", "Ceed"),
    ("kia", "cee-d-sw"): ("ceed", "Ceed"),
    ("kia", "pro-cee-d"): ("ceed", "Ceed"),
    ("kia", "pro-cee-d-gt"): ("ceed", "Ceed"),
    ("kia", "cerato-forte"): ("cerato", "Cerato"),
    ("kia", "cerato-spectra"): ("cerato", "Cerato"),
    ("kia", "optima-magentis"): ("optima", "Optima"),
    ("kia", "optima-sportswagon"): ("optima", "Optima"),
    ("kia", "picanto-x-line"): ("picanto", "Picanto"),
    ("kia", "stonic-gt-line"): ("stonic", "Stonic"),
    ("honda", "jazz-city"): ("city", "City"),
    ("honda", "jazz-fit"): ("jazz", "Jazz"),
    ("honda", "logo-fit"): ("jazz", "Jazz"),
    ("honda", "fr-v-edix"): ("fr-v", "FR-V"),
    ("honda", "accord-euro"): ("accord", "Accord"),
    ("honda", "accord-tourer"): ("accord", "Accord"),
    ("honda", "accord-type-r"): ("accord", "Accord"),
    ("honda", "civic-tourer"): ("civic", "Civic"),
    ("honda", "civic-type-r"): ("civic", "Civic"),
    ("honda", "civic-si-sedan-us"): ("civic", "Civic"),
    ("nissan", "almera-pulsar"): ("almera", "Almera"),
    ("nissan", "navara-frontier"): ("navara", "Navara"),
    ("nissan", "tiida-versa"): ("tiida", "Tiida"),
    ("nissan", "juke-nismo"): ("juke", "Juke"),
    ("nissan", "juke-ev"): ("juke", "Juke"),
    ("suzuki", "escudo-vitara"): ("vitara", "Vitara"),
    ("suzuki", "escudo-grand-vitara"): ("grand-vitara", "Grand Vitara"),
    # Peugeot / Opel / Citroën / Dacia
    ("peugeot", "206-plus"): ("206", "206"),
    ("peugeot", "206-"): ("206", "206"),
    ("peugeot", "partner-combi"): ("partner", "Partner"),
    ("peugeot", "tepee"): ("partner", "Partner"),
    ("opel", "astra-twin-top"): ("astra", "Astra"),
    ("citroen", "c4-picasso"): ("c4-picasso", "C4 Picasso"),
    ("citroen", "grand-c4-picasso"): ("c4-picasso", "C4 Picasso"),
    ("citroen", "xsara-picasso"): ("xsara", "Xsara"),
    ("dacia", "sandero-stepway"): ("sandero", "Sandero"),
    ("dacia", "logan-mcv"): ("logan", "Logan"),
    ("dacia", "logan-mcv-stepway"): ("logan", "Logan"),
    ("dacia", "logan-van"): ("logan", "Logan"),
    ("dacia", "logan-pick-up"): ("logan", "Logan"),
    ("dacia", "dokker-van"): ("dokker", "Dokker"),
    ("dacia", "duster-pick-up"): ("duster", "Duster"),
    # Chery / BYD / MG / Cupra
    ("chery", "tiggo-7"): ("tiggo-7-pro", "Tiggo 7 Pro"),
    ("chery", "tiggo-8"): ("tiggo-8-pro", "Tiggo 8 Pro"),
    ("byd", "sealion-7"): ("sealion-7", "Sealion 7"),
    ("mg", "mg-4"): ("mg4", "MG4 Electric"),
    ("mg", "mg-3"): ("mg3", "MG3"),
    ("mg", "mg-5"): ("mg5", "MG5"),
    ("mg", "xpower"): ("mg4", "MG4 Electric"),
    ("cupra", "leon-sportstourer"): ("leon", "Leon"),
    # Mercedes-Benz (eksiksiz seri birleştirme)
    ("mercedes-benz", "mercedes-benz-a-class"): ("a-serisi", "A-Serisi"),
    ("mercedes-benz", "mercedes-benz-a-klasse"): ("a-serisi", "A-Serisi"),
    ("mercedes-benz", "mercedes-benz-a-klasse-amg"): ("a-serisi", "A-Serisi"),
    ("mercedes-benz", "mercedes-benz-a-klasse-saloon"): ("a-serisi", "A-Serisi"),
    ("mercedes-benz", "mercedes-benz-b-klasse"): ("b-serisi", "B-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-class"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-class-ev"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-klasse"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-klasse-all-terrain"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-klasse-amg"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-klasse-and-predecessors"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-klasse-coupe-amg"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-klasse-sportcoupe-clc"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-klasse-t-modell"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-c-klasse-t-modell-amg"): ("c-serisi", "C-Serisi"),
    ("mercedes-benz", "mercedes-benz-cla-klasse"): ("cla", "CLA"),
    ("mercedes-benz", "mercedes-benz-cla-45"): ("cla", "CLA"),
    ("mercedes-benz", "mercedes-benz-cla-shooting-brake"): ("cla", "CLA"),
    ("mercedes-benz", "mercedes-benz-cle"): ("cle", "CLE"),
    ("mercedes-benz", "mercedes-benz-clk-amg"): ("clk", "CLK"),
    ("mercedes-benz", "mercedes-benz-clk-amg-cabrio"): ("clk", "CLK"),
    ("mercedes-benz", "mercedes-benz-cls-klasse"): ("cls", "CLS"),
    ("mercedes-benz", "mercedes-benz-cls-amg"): ("cls", "CLS"),
    ("mercedes-benz", "mercedes-benz-cls-shooting-brake"): ("cls", "CLS"),
    ("mercedes-benz", "mercedes-benz-cls-shooting-brake-amg"): ("cls", "CLS"),
    ("mercedes-benz", "mercedes-benz-cl-klasse-and-predecessors"): ("cl-serisi", "CL-Serisi"),
    ("mercedes-benz", "mercedes-benz-cl-amg"): ("cl-serisi", "CL-Serisi"),
    ("mercedes-benz", "mercedes-benz-e-klasse-and-predecessors"): ("e-serisi", "E-Serisi"),
    ("mercedes-benz", "mercedes-benz-e-klasse-amg"): ("e-serisi", "E-Serisi"),
    ("mercedes-benz", "mercedes-benz-e-klasse-cabriolet-and-predecessors"): ("e-serisi", "E-Serisi"),
    ("mercedes-benz", "mercedes-benz-e-klasse-coupe-and-predecessors"): ("e-serisi", "E-Serisi"),
    ("mercedes-benz", "mercedes-benz-e-klasse-t-modell"): ("e-serisi", "E-Serisi"),
    ("mercedes-benz", "mercedes-benz-e-klasse-t-modell-amg"): ("e-serisi", "E-Serisi"),
    ("mercedes-benz", "mercedes-benz-e-class-t-modell-all-terrain"): ("e-serisi", "E-Serisi"),
    ("mercedes-benz", "mercedes-benz-s-class"): ("s-serisi", "S-Serisi"),
    ("mercedes-benz", "mercedes-benz-s-klasse"): ("s-serisi", "S-Serisi"),
    ("mercedes-benz", "mercedes-benz-s-klasse-amg"): ("s-serisi", "S-Serisi"),
    ("mercedes-benz", "mercedes-benz-s-klasse-and-predecessors"): ("s-serisi", "S-Serisi"),
    ("mercedes-benz", "mercedes-benz-s-class-coupe-amg"): ("s-serisi", "S-Serisi"),
    ("mercedes-benz", "mercedes-benz-sl-klasse"): ("sl", "SL"),
    ("mercedes-benz", "mercedes-benz-sl-amg"): ("sl", "SL"),
    ("mercedes-benz", "mercedes-benz-slc-class"): ("slc-slk", "SLC / SLK"),
    ("mercedes-benz", "mercedes-benz-slk-klasse"): ("slc-slk", "SLC / SLK"),
    ("mercedes-benz", "mercedes-benz-slk-amg"): ("slc-slk", "SLC / SLK"),
    ("mercedes-benz", "mercedes-benz-gla"): ("gla", "GLA"),
    ("mercedes-benz", "mercedes-benz-glb"): ("glb", "GLB"),
    ("mercedes-benz", "mercedes-benz-glc-class"): ("glc", "GLC"),
    ("mercedes-benz", "mercedes-benz-gle-class"): ("gle", "GLE"),
    ("mercedes-benz", "mercedes-benz-glk-klasse"): ("glk", "GLK"),
    ("mercedes-benz", "mercedes-benz-gls-class"): ("gls", "GLS / GL"),
    ("mercedes-benz", "mercedes-benz-gl-klasse"): ("gls", "GLS / GL"),
    ("mercedes-benz", "mercedes-benz-gl-klasse-amg"): ("gls", "GLS / GL"),
    ("mercedes-benz", "mercedes-benz-g-klasse"): ("g-serisi", "G-Serisi"),
    ("mercedes-benz", "mercedes-benz-g-klasse-amg"): ("g-serisi", "G-Serisi"),
    ("mercedes-benz", "mercedes-benz-g-klasse-kurz"): ("g-serisi", "G-Serisi"),
    ("mercedes-benz", "mercedes-benz-m-klasse"): ("ml-serisi", "ML / M-Serisi"),
    ("mercedes-benz", "mercedes-benz-m-klasse-amg"): ("ml-serisi", "ML / M-Serisi"),
    ("mercedes-benz", "mercedes-benz-r-klasse"): ("r-serisi", "R-Serisi"),
    ("mercedes-benz", "mercedes-benz-r-klasse-amg"): ("r-serisi", "R-Serisi"),
    ("mercedes-benz", "mercedes-benz-r-klasse-lang"): ("r-serisi", "R-Serisi"),
    ("mercedes-benz", "mercedes-benz-eqa"): ("eqa", "EQA"),
    ("mercedes-benz", "mercedes-benz-eqb"): ("eqb", "EQB"),
    ("mercedes-benz", "mercedes-benz-eqc"): ("eqc", "EQC"),
    ("mercedes-benz", "mercedes-benz-eqe"): ("eqe", "EQE"),
    ("mercedes-benz", "mercedes-benz-eqe-suv"): ("eqe-suv", "EQE SUV"),
    ("mercedes-benz", "mercedes-benz-eqs"): ("eqs", "EQS"),
    ("mercedes-benz", "mercedes-benz-eqs-suv"): ("eqs-suv", "EQS SUV"),
    ("mercedes-benz", "mercedes-benz-eqt"): ("eqt", "EQT"),
    ("mercedes-benz", "mercedes-benz-eqv"): ("eqv", "EQV"),
    ("mercedes-benz", "mercedes-benz-v-class-and-predecessors"): ("v-serisi-vito", "V-Serisi / Vito"),
    ("mercedes-benz", "mercedes-benz-vito"): ("v-serisi-vito", "V-Serisi / Vito"),
    ("mercedes-benz", "mercedes-benz-viano"): ("v-serisi-vito", "V-Serisi / Vito"),
    ("mercedes-benz", "mercedes-benz-citan"): ("citan", "Citan"),
    ("mercedes-benz", "mercedes-benz-t-class"): ("t-serisi", "T-Serisi"),
    ("mercedes-benz", "mercedes-benz-x-class"): ("x-serisi", "X-Serisi"),
    ("mercedes-benz", "mercedes-benz-vaneo"): ("vaneo", "Vaneo"),
    # BMW
    ("bmw", "1-series"): ("1-serisi", "1 Serisi"),
    ("bmw", "1-series-m"): ("1-serisi", "1 Serisi"),
    ("bmw", "2-series"): ("2-serisi", "2 Serisi"),
    ("bmw", "2-series-active-tourer"): ("2-serisi", "2 Serisi"),
    ("bmw", "2-series-gran"): ("2-serisi", "2 Serisi"),
    ("bmw", "2-series-gran-tourer"): ("2-serisi", "2 Serisi"),
    ("bmw", "3-series"): ("3-serisi", "3 Serisi"),
    ("bmw", "3-series-compact"): ("3-serisi", "3 Serisi"),
    ("bmw", "3-series-gran-turismo"): ("3-serisi", "3 Serisi"),
    ("bmw", "4-series"): ("4-serisi", "4 Serisi"),
    ("bmw", "4-series-gran"): ("4-serisi", "4 Serisi"),
    ("bmw", "5-series"): ("5-serisi", "5 Serisi"),
    ("bmw", "5-series-gran-turismo"): ("5-serisi", "5 Serisi"),
    ("bmw", "6-series"): ("6-serisi", "6 Serisi"),
    ("bmw", "6-series-gran"): ("6-serisi", "6 Serisi"),
    ("bmw", "6-series-gran-turismo"): ("6-serisi", "6 Serisi"),
    ("bmw", "7-series"): ("7-serisi", "7 Serisi"),
    ("bmw", "8-series"): ("8-serisi", "8 Serisi"),
    ("bmw", "8-series-gran"): ("8-serisi", "8 Serisi"),
    ("bmw", "x3-m"): ("x3", "X3"),
    ("bmw", "x4-m"): ("x4", "X4"),
    ("bmw", "x5-m"): ("x5", "X5"),
    ("bmw", "x6-m"): ("x6", "X6"),
    ("bmw", "ix-m"): ("ix", "iX"),
    ("bmw", "m6-cabrio"): ("6-serisi", "6 Serisi"),
    ("bmw", "m6-gran"): ("6-serisi", "6 Serisi"),
    ("bmw", "m8-gran"): ("8-serisi", "8 Serisi"),
    # Audi
    ("audi", "a1-quattro"): ("a1", "A1"),
    ("audi", "a3-allstreet"): ("a3", "A3"),
    ("audi", "s3"): ("a3", "A3"),
    ("audi", "rs-3"): ("a3", "A3"),
    ("audi", "a4-allroad"): ("a4", "A4"),
    ("audi", "a4-avant"): ("a4", "A4"),
    ("audi", "s4"): ("a4", "A4"),
    ("audi", "s4-avant"): ("a4", "A4"),
    ("audi", "rs-4"): ("a4", "A4"),
    ("audi", "rs-4-avant"): ("a4", "A4"),
    ("audi", "a5-avant"): ("a5", "A5"),
    ("audi", "s5"): ("a5", "A5"),
    ("audi", "s5-avant"): ("a5", "A5"),
    ("audi", "rs-5"): ("a5", "A5"),
    ("audi", "rs5-avant"): ("a5", "A5"),
    ("audi", "a6-allroad"): ("a6", "A6"),
    ("audi", "a6-allroad-suv"): ("a6", "A6"),
    ("audi", "a6-avant"): ("a6", "A6"),
    ("audi", "s6"): ("a6", "A6"),
    ("audi", "s6-avant"): ("a6", "A6"),
    ("audi", "rs6"): ("a6", "A6"),
    ("audi", "rs6-avant"): ("a6", "A6"),
    ("audi", "s7"): ("a7", "A7"),
    ("audi", "rs7"): ("a7", "A7"),
    ("audi", "s8"): ("a8", "A8"),
    ("audi", "s8-plus"): ("a8", "A8"),
    ("audi", "sq2"): ("q2", "Q2"),
    ("audi", "rs-q3"): ("q3", "Q3"),
    ("audi", "q4"): ("q4-e-tron", "Q4 e-tron"),
    ("audi", "sq5"): ("q5", "Q5"),
    ("audi", "q6"): ("q6-e-tron", "Q6 e-tron"),
    ("audi", "sq6"): ("q6-e-tron", "Q6 e-tron"),
    ("audi", "sq7"): ("q7", "Q7"),
    ("audi", "rs-q8"): ("q8", "Q8"),
    ("audi", "sq8"): ("q8", "Q8"),
    ("audi", "e-tron"): ("q8-e-tron", "Q8 e-tron"),
    ("audi", "sq8-e-tron"): ("q8-e-tron", "Q8 e-tron"),
    ("audi", "tt-rs"): ("tt", "TT"),
    # Volvo / Land Rover / Jeep / Alfa / Mazda / Mitsubishi / Porsche / Isuzu / DS
    ("volvo", "v40-cross-country"): ("v40", "V40"),
    ("volvo", "v60-cross-country"): ("v60", "V60"),
    ("volvo", "v60-polestar"): ("v60", "V60"),
    ("volvo", "v90-cross-country"): ("v90", "V90"),
    ("volvo", "s60-cross-country"): ("s60", "S60"),
    ("volvo", "s60-polestar"): ("s60", "S60"),
    ("volvo", "xc60-polestar"): ("xc60", "XC60"),
    ("volvo", "ex30-cross-country"): ("ex30", "EX30"),
    ("volvo", "ex60-cross-country"): ("ex60", "EX60"),
    ("land-rover", "defender-90"): ("defender", "Defender"),
    ("land-rover", "defender-110"): ("defender", "Defender"),
    ("land-rover", "defender-130"): ("defender", "Defender"),
    ("land-rover", "defender-octa"): ("defender", "Defender"),
    ("land-rover", "range-rover-l"): ("range-rover", "Range Rover"),
    ("land-rover", "range-rover-phev"): ("range-rover", "Range Rover"),
    ("land-rover", "range-rover-sport-phev"): ("range-rover-sport", "Range Rover Sport"),
    ("land-rover", "range-rover-sport-svr"): ("range-rover-sport", "Range Rover Sport"),
    ("jeep", "cherokee-liberty"): ("cherokee", "Cherokee"),
    ("jeep", "wrangler-rubicon"): ("wrangler", "Wrangler"),
    ("jeep", "wrangler-unlimited"): ("wrangler", "Wrangler"),
    ("alfa-romeo", "156-sportwagon"): ("156", "156"),
    ("alfa-romeo", "159-sportwagon"): ("159", "159"),
    ("alfa-romeo", "giulia-gta"): ("giulia", "Giulia"),
    ("alfa-romeo", "giulia-quadrifoglio"): ("giulia", "Giulia"),
    ("alfa-romeo", "giulia-veloce"): ("giulia", "Giulia"),
    ("alfa-romeo", "giulietta-quadrifoglio-verde"): ("giulietta", "Giulietta"),
    ("mazda", "2-demio"): ("mazda2", "Mazda2"),
    ("mazda", "3-axela"): ("mazda3", "Mazda3"),
    ("mazda", "3-mps-mazdaspeed-3"): ("mazda3", "Mazda3"),
    ("mazda", "6-atenza"): ("mazda6", "Mazda6"),
    ("mitsubishi", "asx-rvr-outlander-sport"): ("asx", "ASX"),
    ("mitsubishi", "outlander-airtrek"): ("outlander", "Outlander"),
    ("mitsubishi", "l-200"): ("l200", "L200"),
    ("mitsubishi", "lancer-combi"): ("lancer", "Lancer"),
    ("mitsubishi", "lancer-evolution"): ("lancer", "Lancer"),
    ("mitsubishi", "colt-czc"): ("colt", "Colt"),
    ("isuzu", "rodeo-d-max"): ("d-max", "D-Max"),
    ("chevrolet", "aveo-kalos"): ("aveo", "Aveo"),
    ("chevrolet", "matiz-spark"): ("spark", "Spark"),
    ("chevrolet", "nubira-lacetti"): ("lacetti", "Lacetti"),
    ("porsche", "911-carrera"): ("911", "911"),
    ("porsche", "911-carrera-4"): ("911", "911"),
    ("porsche", "911-carrera-4s"): ("911", "911"),
    ("porsche", "911-carrera-s"): ("911", "911"),
    ("porsche", "911-carrera-t"): ("911", "911"),
    ("porsche", "911-carrera-gts"): ("911", "911"),
    ("porsche", "911-carrera-4-gts"): ("911", "911"),
    ("porsche", "911-turbo"): ("911", "911"),
    ("porsche", "911-turbo-s"): ("911", "911"),
    ("porsche", "911-targa-4"): ("911", "911"),
    ("porsche", "911-targa-4s"): ("911", "911"),
    ("porsche", "911-targa"): ("911", "911"),
    ("porsche", "911-sport-classic"): ("911", "911"),
    ("porsche", "911-gt2"): ("911", "911"),
    ("porsche", "911-gt3"): ("911", "911"),
    ("porsche", "carrera"): ("911", "911"),
    ("porsche", "boxster"): ("718", "718 Boxster / Cayman"),
    ("porsche", "boxster-s"): ("718", "718 Boxster / Cayman"),
    ("porsche", "718"): ("718", "718 Boxster / Cayman"),
    ("porsche", "718-boxster"): ("718", "718 Boxster / Cayman"),
    ("porsche", "718-boxster-s"): ("718", "718 Boxster / Cayman"),
    ("porsche", "718-cayman"): ("718", "718 Boxster / Cayman"),
    ("porsche", "718-cayman-s"): ("718", "718 Boxster / Cayman"),
    ("porsche", "718-cayman-gt4"): ("718", "718 Boxster / Cayman"),
    ("porsche", "cayenne-coupe"): ("cayenne", "Cayenne"),
    ("porsche", "cayenne-diesel"): ("cayenne", "Cayenne"),
    ("porsche", "cayenne-electric"): ("cayenne", "Cayenne"),
    ("porsche", "cayenne-s"): ("cayenne", "Cayenne"),
    ("porsche", "cayenne-s-diesel"): ("cayenne", "Cayenne"),
    ("porsche", "cayenne-turbo"): ("cayenne", "Cayenne"),
    ("porsche", "macan-electric"): ("macan", "Macan"),
    ("porsche", "panamera-sport-turismo"): ("panamera", "Panamera"),
    ("porsche", "taycan-cross-turismo"): ("taycan", "Taycan"),
    ("jaguar", "f-pace-svr"): ("f-pace", "F-Pace"),
    ("jaguar", "f-type-svr"): ("f-type", "F-Type"),
    ("jaguar", "xe-sv"): ("xe", "XE"),
    ("jaguar", "xfr"): ("xf", "XF"),
    ("jaguar", "xjr"): ("xj", "XJ"),
    ("jaguar", "xkr"): ("xk", "XK"),
    ("land-rover", "discovery-svx"): ("discovery", "Discovery"),
    ("skoda", "enyaq-coupe"): ("enyaq", "Enyaq"),
    ("peugeot", "206-cc"): ("206", "206"),
    ("peugeot", "207-cc"): ("207", "207"),
    ("peugeot", "307-cc"): ("307", "307"),
    ("peugeot", "308-cc"): ("308", "308"),
    ("peugeot", "508-rxh"): ("508", "508"),
    ("opel", "astra-gtc"): ("astra", "Astra"),
    ("opel", "adam-rocks"): ("adam", "Adam"),
    ("audi", "80-avant-rs2"): ("a4", "A4"),
    ("audi", "coupe-s2"): ("a5", "A5"),
    ("audi", "e5"): ("a6", "A6"),
    ("audi", "cabriolet"): ("a4", "A4"),
    ("audi", "coupe"): ("a5", "A5"),
    ("ds", "automobiles-ds-3"): ("ds-3", "DS 3"),
    ("ds", "automobiles-ds-3-cabrio"): ("ds-3", "DS 3"),
    ("ds", "automobiles-ds-3-crossback"): ("ds-3", "DS 3"),
    ("ds", "automobiles-ds-4"): ("ds-4", "DS 4"),
    ("ds", "automobiles-ds-5"): ("ds-5", "DS 5"),
    ("ds", "automobiles-ds-7"): ("ds-7", "DS 7"),
    ("ds", "automobiles-ds-9"): ("ds-9", "DS 9"),
    ("smart", "fortwo-cabrio"): ("fortwo", "fortwo"),
    ("smart", "fortwo-brabus"): ("fortwo", "fortwo"),
    ("smart", "forfour-brabus"): ("forfour", "forfour"),
    ("jaguar", "xf-sportbrake"): ("xf", "XF"),
    ("lexus", "is"): ("is", "IS"),
}

EK_SONEKLER = (
    " sports tourer", " shooting brake", " country tourer", " allroad", " alltrack",
    " cross country", " crosswagon", " sportwagon", " caravan", " break", " combi",
    " variant", " estate", " tourer", " cabrio", " cabriolet", " coupe", " saloon",
    " sedan", " hatchback", " stepway", " street", " gti", " gtd", " gte", " opc",
    " gsi", " gse", " cupra", " vrs", " rs", " st", " gt", " r", " amg", " mps",
    " veloce", " quadrifoglio", " 4x4", " scout", " living", " trekking", " urban",
    " t-modell",
)

# gor3a'da bulunmayan ama Türkiye pazarında yüksek hacimli ticari / güncel modeller
EK_TURKIYE_MODELLERI: list[dict[str, Any]] = [
    {
        "marka": "mercedes-benz",
        "slug": "sprinter",
        "ad": "Sprinter",
        "nesiller": [{
            "slug": "sprinter-3",
            "ad": "Sprinter (3. nesil)",
            "yil_baslangic": 2018,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "mercedes-sprinter-20d-150", "ad": "2.0 CDI 150 hp", "aile": "B47", "guc_hp": 150, "sanziman": "manuel"},
                {"slug": "mercedes-sprinter-20d-170", "ad": "2.0 CDI 170 hp Otomatik", "aile": "B47", "guc_hp": 170, "sanziman": "otomatik"},
            ],
        }],
    },
    {
        "marka": "renault",
        "slug": "trafic",
        "ad": "Trafic",
        "nesiller": [{
            "slug": "trafic-3",
            "ad": "Trafic (3. nesil)",
            "yil_baslangic": 2015,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "renault-trafic-20dci-150", "ad": "2.0 Blue dCi 150 hp", "aile": "TDI20", "guc_hp": 150, "sanziman": "manuel"},
            ],
        }],
    },
    {
        "marka": "renault",
        "slug": "master",
        "ad": "Master",
        "nesiller": [{
            "slug": "master-3",
            "ad": "Master (3. nesil)",
            "yil_baslangic": 2011,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "renault-master-23dci-150", "ad": "2.3 dCi 150 hp", "aile": "D4D24", "guc_hp": 150, "sanziman": "manuel"},
            ],
        }],
    },
    {
        "marka": "fiat",
        "slug": "ducato",
        "ad": "Ducato",
        "nesiller": [{
            "slug": "ducato-3",
            "ad": "Ducato (3. nesil)",
            "yil_baslangic": 2014,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "fiat-ducato-22mjt-140", "ad": "2.2 Multijet 140 hp", "aile": "D4D24", "guc_hp": 140, "sanziman": "manuel"},
            ],
        }],
    },
    {
        "marka": "fiat",
        "slug": "scudo",
        "ad": "Scudo",
        "nesiller": [{
            "slug": "scudo-3",
            "ad": "Scudo",
            "yil_baslangic": 2022,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "fiat-scudo-20mjt-145", "ad": "2.0 Multijet 145 hp Otomatik", "aile": "TDI20", "guc_hp": 145, "sanziman": "otomatik"},
            ],
        }],
    },
    {
        "marka": "peugeot",
        "slug": "boxer",
        "ad": "Boxer",
        "nesiller": [{
            "slug": "boxer-3",
            "ad": "Boxer",
            "yil_baslangic": 2014,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "peugeot-boxer-22hdi-140", "ad": "2.2 BlueHDi 140 hp", "aile": "D4D24", "guc_hp": 140, "sanziman": "manuel"},
            ],
        }],
    },
    {
        "marka": "peugeot",
        "slug": "bipper",
        "ad": "Bipper",
        "nesiller": [{
            "slug": "bipper-1",
            "ad": "Bipper",
            "yil_baslangic": 2008,
            "yil_bitis": 2017,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "peugeot-bipper-13hdi-75", "ad": "1.3 HDi 75 hp", "aile": "MJT13", "guc_hp": 75, "sanziman": "manuel"},
            ],
        }],
    },
    {
        "marka": "citroen",
        "slug": "jumper",
        "ad": "Jumper",
        "nesiller": [{
            "slug": "jumper-3",
            "ad": "Jumper",
            "yil_baslangic": 2014,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "citroen-jumper-22hdi-140", "ad": "2.2 BlueHDi 140 hp", "aile": "D4D24", "guc_hp": 140, "sanziman": "manuel"},
            ],
        }],
    },
    {
        "marka": "citroen",
        "slug": "jumpy",
        "ad": "Jumpy",
        "nesiller": [{
            "slug": "jumpy-3",
            "ad": "Jumpy / SpaceTourer",
            "yil_baslangic": 2016,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "citroen-jumpy-20hdi-180", "ad": "2.0 BlueHDi 180 hp EAT8", "aile": "TDI20", "guc_hp": 180, "sanziman": "otomatik"},
            ],
        }],
    },
    {
        "marka": "opel",
        "slug": "vivaro",
        "ad": "Vivaro",
        "nesiller": [{
            "slug": "vivaro-c",
            "ad": "Vivaro",
            "yil_baslangic": 2019,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "opel-vivaro-20d-145", "ad": "2.0 Dizel 145 hp", "aile": "TDI20", "guc_hp": 145, "sanziman": "otomatik"},
            ],
        }],
    },
    {
        "marka": "volkswagen",
        "slug": "crafter",
        "ad": "Crafter",
        "nesiller": [{
            "slug": "crafter-2",
            "ad": "Crafter (2. nesil)",
            "yil_baslangic": 2017,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "volkswagen-crafter-20tdi-140", "ad": "2.0 TDI 140 hp", "aile": "TDI20", "guc_hp": 140, "sanziman": "manuel"},
            ],
        }],
    },
    {
        "marka": "iveco",
        "slug": "daily",
        "ad": "Daily",
        "nesiller": [{
            "slug": "daily-6",
            "ad": "Daily",
            "yil_baslangic": 2014,
            "govde": ["sw"],
            "motorlar": [
                {"slug": "iveco-daily-23-136", "ad": "2.3 Dizel 136 hp", "aile": "D4D24", "guc_hp": 136, "sanziman": "manuel"},
                {"slug": "iveco-daily-30-180", "ad": "3.0 Dizel 180 hp Hi-Matic", "aile": "D4D24", "guc_hp": 180, "sanziman": "otomatik"},
            ],
        }],
    },
    {
        "marka": "jaecoo",
        "slug": "j7",
        "ad": "J7",
        "nesiller": [{
            "slug": "jaecoo-j7-1",
            "ad": "J7",
            "yil_baslangic": 2024,
            "govde": ["suv"],
            "motorlar": [
                {"slug": "jaecoo-j7-16tgdi-145", "ad": "1.6 TGDI 145 hp DCT", "aile": "ACT16", "guc_hp": 145, "sanziman": "otomatik"},
            ],
        }],
    },
    {
        "marka": "skywell",
        "slug": "et5",
        "ad": "ET5",
        "nesiller": [{
            "slug": "skywell-et5-1",
            "ad": "ET5",
            "yil_baslangic": 2022,
            "govde": ["suv"],
            "motorlar": [
                {"slug": "skywell-et5-ev-204", "ad": "Elektrikli 204 hp", "aile": "EV", "guc_hp": 204, "sanziman": "otomatik"},
            ],
        }],
    },
    {
        "marka": "leapmotor",
        "slug": "t03",
        "ad": "T03",
        "nesiller": [{
            "slug": "leapmotor-t03-1",
            "ad": "T03",
            "yil_baslangic": 2023,
            "govde": ["hatchback"],
            "motorlar": [
                {"slug": "leapmotor-t03-ev-95", "ad": "Elektrikli 95 hp", "aile": "EV", "guc_hp": 95, "sanziman": "otomatik"},
            ],
        }],
    },
    {
        "marka": "leapmotor",
        "slug": "c10",
        "ad": "C10",
        "nesiller": [{
            "slug": "leapmotor-c10-1",
            "ad": "C10",
            "yil_baslangic": 2024,
            "govde": ["suv"],
            "motorlar": [
                {"slug": "leapmotor-c10-ev-218", "ad": "Elektrikli 218 hp", "aile": "EV", "guc_hp": 218, "sanziman": "otomatik"},
            ],
        }],
    },
]


def slugify(metin: str | None) -> str:
    if not metin:
        return ""
    s = metin.translate(TR_HARF)
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode("ascii")
    s = s.lower().strip()
    s = re.sub(r"[^a-z0-9]+", "-", s)
    return s.strip("-")


def govde_esle(gen_name: str | None, body_type: str | None, model_slug: str = "") -> str:
    m = f"{gen_name or ''} {body_type or ''}".lower()
    if any(k in m for k in ("estate", "wagon", "tourer", "break", "variant", "combi", "t-modell", "sw", "van", "kasten")):
        return "sw"
    if any(k in m for k in ("suv", "crossover", "4x4", "allroad", "alltrack", "sav", "pickup", "pick-up")):
        return "suv"
    if any(k in m for k in ("sedan", "saloon", "berline", "notchback", "limousine")):
        return "sedan"
    ms = model_slug.lower()
    if ms in {
        "gla", "glb", "glc", "gle", "glk", "gls", "g-serisi", "ml-serisi", "eqa", "eqb", "eqc", "eqe-suv", "eqs-suv", "x-serisi",
        "x1", "x2", "x3", "x4", "x5", "x6", "x7", "xm", "ix", "ix1", "ix2", "ix3",
        "q2", "q3", "q4-e-tron", "q5", "q6-e-tron", "q7", "q8", "q8-e-tron",
        "xc40", "xc60", "xc70", "xc90", "ex30", "ex40", "ex60", "ex90",
        "cayenne", "macan", "defender", "discovery", "discovery-sport", "range-rover", "range-rover-sport", "range-rover-velar", "range-rover-evoque", "freelander",
        "avenger", "cherokee", "compass", "grand-cherokee", "patriot", "renegade", "wrangler",
        "vitara", "grand-vitara", "jimny", "s-cross", "across", "captiva", "blazer", "trax", "tracker",
        "forester", "outback", "crosstrek", "asx", "outlander", "eclipse-cross", "pajero", "l200",
        "tiguan", "touareg", "t-roc", "t-cross", "taigo", "amarok", "kodiaq", "karoq", "kamiq", "yeti",
        "tucson", "santa-fe", "kona", "bayon", "sportage", "sorento", "niro", "stonic", "seltos",
        "qashqai", "juke", "x-trail", "navara", "ariya", "cr-v", "hr-v", "zr-v", "d-max",
        "rav4", "c-hr", "corolla-cross", "yaris-cross", "hilux", "land-cruiser", "bz4x",
        "mokka", "crossland", "grandland", "frontera", "antara", "2008", "3008", "5008",
        "c3-aircross", "c4-aircross", "c5-aircross", "captur", "kadjar", "austral", "koleos", "arkana", "rafale", "symbioz", "duster", "bigster",
        "ateca", "arona", "tarraco", "formentor", "terramar", "500x", "600", "puma", "kuga", "ecosport", "edge", "explorer", "bronco",
        "tiggo-7-pro", "tiggo-8-pro", "tiggo-9", "omoda-5", "t10x", "seal-u", "atto-3", "model-y", "hs", "zs", "marvel",
        "e-pace", "f-pace", "i-pace", "nx", "rx", "ux", "lbx", "gx", "lx", "rz", "stelvio", "tonale", "grecale", "levante",
        "korando", "rexton", "tivoli", "torres", "kyron", "actyon", "musso", "countryman", "terios", "j7", "et5", "c10",
    }:
        return "suv"
    if ms in {
        "citan", "v-serisi-vito", "sprinter", "t-serisi", "eqt", "eqv", "vaneo", "r-serisi",
        "caddy", "transporter", "multivan", "caravelle", "crafter", "sharan", "touran",
        "doblo", "fiorino", "ducato", "scudo", "kangoo", "trafic", "master", "dokker", "lodgy", "jogger", "espace", "scenic",
        "berlingo", "jumpy", "jumper", "nemo", "partner", "rifter", "boxer", "bipper", "traveller", "combo", "vivaro", "meriva", "zafira",
        "tourneo-courier", "tourneo-connect", "transit-custom", "transit", "b-max", "c-max", "s-max", "galaxy", "daily", "starex-h1", "staria", "carnival",
    }:
        return "sw"
    if ms in {
        "c-serisi", "e-serisi", "s-serisi", "cla", "cls", "cle", "clk", "cl-serisi", "eqe", "eqs",
        "3-serisi", "5-serisi", "6-serisi", "7-serisi", "8-serisi", "i4", "i5", "i7",
        "a4", "a5", "a6", "a7", "a8", "e-tron-gt", "taycan", "panamera",
        "s40", "s60", "s70", "s80", "s90", "giulia", "156", "159", "166", "ghibli", "quattroporte",
        "xe", "xf", "xj", "es", "gs", "is", "ls", "passat", "jetta", "arteon", "cc", "phaeton",
        "mondeo", "focus", "civic", "city", "accord", "corolla", "camry", "avensis", "egea", "linea", "albea",
        "fluence", "taliant", "megane", "talisman", "laguna", "latitude", "symbol", "logan", "elantra", "accent-blue", "sonata", "i40",
        "301", "508", "407", "c-elysee", "c5", "c6", "octavia", "superb", "rapid", "insignia", "vectra", "omega", "toledo", "exeo",
        "cerato", "optima", "k5", "mazda6", "impreza", "legacy", "cruze", "epica", "evanda", "lacetti", "model-3", "model-s", "seal", "han", "ioniq-6", "ds-9",
    }:
        return "sedan"
    return "hatchback"


def yakit_esle(fuel_type: str | None, label: str | None) -> str:
    f = f"{fuel_type or ''} {label or ''}".lower()
    if "electric" in f and "hybrid" not in f:
        return "elektrik"
    if "hybrid" in f or "phev" in f or "mhev" in f or "e-tech" in f or "e-power" in f:
        return "hibrit"
    if "diesel" in f or "dci" in f or "multijet" in f or "tdi" in f or "hdi" in f or "cdti" in f or "cdi" in f:
        return "dizel"
    if "lpg" in f or "bifuel" in f:
        return "lpg"
    return "benzin"


def sanziman_esle(trans: str | None, label: str | None, gearbox: str | None) -> str | None:
    s = f"{trans or ''} {label or ''} {gearbox or ''}".lower()
    if "edc" in s:
        return "edc"
    if "cvt" in s or "e-cvt" in s:
        return "cvt"
    if any(k in s for k in ("automatic", "dsg", "dct", "tiptronic", "eat", "s tronic", "s-tronic", "7g", "8g", "9g", "at", "amt", "pdK".lower())):
        return "otomatik"
    if any(k in s for k in ("manual", "mt", "5-speed", "6-speed")):
        return "manuel"
    return None


def aile_esle(yakit: str, cc: int | None, label: str, marka: str) -> str:
    lb = label.lower()
    if yakit == "elektrik":
        return "EV"
    if yakit == "dizel":
        if cc and cc <= 1400 or "1.3" in lb:
            return "MJT13"
        if cc and cc <= 1560 or "1.5" in lb:
            if marka in ("peugeot", "citroen", "opel"):
                return "DV5"
            if marka == "ford":
                return "TDCI15"
            return "K9K"
        if cc and cc <= 1780 or "1.6" in lb or "1.7" in lb:
            if marka == "fiat":
                return "MJT16"
            if marka in ("hyundai", "kia"):
                return "CRDI16"
            if marka in ("peugeot", "citroen"):
                return "DV6"
            if marka == "opel":
                return "B16DT"
            if marka in ("renault", "nissan"):
                return "R9M"
            return "TDI16"
        if cc and cc <= 2150 or "2.0" in lb:
            if marka == "ford":
                return "ECOBLUE20"
            if marka in ("bmw", "mercedes-benz"):
                return "B47"
            return "TDI20"
        return "D4D24"
    if yakit == "hibrit":
        if "plug-in" in lb or "phev" in lb:
            return "PHEV15"
        if "e-power" in lb:
            return "EPOWER15"
        if "e:hev" in lb or marka == "honda":
            return "L15HEV"
        if "1.8" in lb or (cc and 1750 <= cc <= 1900):
            return "2ZR"
        if cc and cc <= 1350:
            return "ETEC12"
        if cc and cc <= 1550:
            return "GSE15" if marka == "fiat" else "HYB15"
        return "HYB16"
    # Benzin / LPG
    if cc and cc <= 1080 or "1.0" in lb or "0.9" in lb:
        if "0.9" in lb:
            return "H4B"
        if marka in ("renault", "dacia"):
            return "H4D" if ("tce" in lb or "turbo" in lb) else "B4D"
        if marka == "ford":
            return "ECOBOOST10"
        if marka in ("hyundai", "kia"):
            return "TGDI10" if ("t-gdi" in lb or "turbo" in lb) else "MPI10"
        if marka == "nissan":
            return "DIGT10"
        return "TSI10"
    if cc and cc <= 1280 or "1.2" in lb:
        if marka in ("peugeot", "citroen", "opel"):
            return "EB2"
        if marka in ("hyundai", "kia"):
            return "MPI12"
        return "TSI12"
    if cc and cc <= 1450 or "1.3" in lb or "1.4" in lb:
        if "1.3" in lb and marka in ("renault", "dacia", "nissan", "mercedes-benz"):
            return "H5H"
        if marka == "fiat":
            return "FIRE14"
        if marka in ("hyundai", "kia"):
            return "MPI14"
        if marka == "opel":
            return "A14NET"
        return "TSI14"
    if cc and cc <= 1650 or "1.5" in lb or "1.6" in lb:
        if "1.5" in lb:
            if marka == "toyota":
                return "M15A"
            if marka == "ford":
                return "ECOBOOST15" if "ecoboost" in lb else "TIVCT15"
            if marka == "honda":
                return "L15T" if "turbo" in lb else "L15Z"
            if marka in ("hyundai", "kia"):
                return "TGDI15"
            if marka == "mercedes-benz":
                return "M264"
            return "TSI15"
        if marka in ("renault", "dacia"):
            return "K4M" if "16v" in lb else "H4M"
        if marka == "chery":
            return "ACT16"
        if marka in ("bmw", "mini"):
            return "B48T16"
        if marka in ("hyundai", "kia"):
            return "TGDI16" if ("t-gdi" in lb or "turbo" in lb) else "MPI16"
        return "TSI15"
    return "B48T16"


def model_kanonik(marka_slug: str, raw_name: str) -> tuple[str, str] | None:
    name = raw_name.strip()
    low = f" {name.lower()} "
    if any(h in low for h in HARIC_PARCALAR):
        return None

    # Marka öneki temizliği
    for prefix in ("MERCEDES BENZ ", "CITROEN ", "SKODA ", "AUTOMOBILES DS "):
        if name.upper().startswith(prefix):
            if prefix == "AUTOMOBILES DS ":
                name = "DS " + name[len(prefix):]
            else:
                name = name[len(prefix):]
            break

    raw_slug = slugify(raw_name)
    if (marka_slug, raw_slug) in OZEL_MODEL_ESLEME:
        return OZEL_MODEL_ESLEME[(marka_slug, raw_slug)]

    clean = name.strip()
    clean_slug = slugify(clean)
    if (marka_slug, clean_slug) in OZEL_MODEL_ESLEME:
        return OZEL_MODEL_ESLEME[(marka_slug, clean_slug)]

    # Alt kasa / gövde / spor soneklerini yinelemeli olarak sıyır ("Octavia Combi RS" -> "Octavia")
    temiz_low = clean.lower()
    degisti = True
    while degisti:
        degisti = False
        for son in EK_SONEKLER:
            if temiz_low.endswith(son):
                temiz_low = temiz_low[:-len(son)].strip()
                clean = clean[:len(temiz_low)].strip()
                degisti = True
                break

    slug = slugify(clean)
    if not slug or len(slug) > 32:
        return None
    if (marka_slug, slug) in OZEL_MODEL_ESLEME:
        return OZEL_MODEL_ESLEME[(marka_slug, slug)]

    return slug, clean


def motor_gorunen_ad(yakit: str, cc: int | None, hp: int | None, sanziman: str | None, fallback: str) -> str:
    if yakit == "elektrik":
        base = "Elektrikli"
    elif cc and cc >= 600:
        litre = f"{cc / 1000:.1f}"
        yakit_ad = {"dizel": "Dizel", "hibrit": "Hybrid", "lpg": "LPG", "benzin": ""}.get(yakit, "")
        base = f"{litre} {yakit_ad}".strip()
    else:
        base = fallback.split("(")[0].strip()[:26]

    parcalar = [base]
    if hp:
        parcalar.append(f"{hp} hp")
    if sanziman in ("otomatik", "cvt", "edc"):
        parcalar.append({"otomatik": "Otomatik", "cvt": "CVT", "edc": "EDC"}[sanziman])
    return " ".join(parcalar)


def kapsamli_agac_olustur(mevcut_yaml: dict[str, Any]) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    zip_yolu = CACHE_DIZIN / "vehicle-data-json.zip"
    openev_yolu = CACHE_DIZIN / "openev" / "open-ev-data-v1.24.0.json"
    if not zip_yolu.exists():
        raise FileNotFoundError(f"Bulunamadı: {zip_yolu}")

    veri = copy.deepcopy(mevcut_yaml)
    aile_sozluk = {f["kod"]: f for f in veri["motor_aileleri"]}

    # Mevcut modelleri & motor slug'larını indeksle (hiçbir mevcut model/slug bozulmaz)
    mevcut_marka_sozluk = {m["slug"]: m for m in veri["markalar"]}
    gorulen_motor_sluglari: set[str] = {
        e["slug"]
        for b in veri["markalar"]
        for md in b["modeller"]
        for ns in md["nesiller"]
        for e in ns["motorlar"]
    }

    # OpenEV lookup
    ev_bilgi: dict[tuple[str, str], list[dict[str, Any]]] = {}
    if openev_yolu.exists():
        ev_raw = json.loads(openev_yolu.read_text(encoding="utf-8"))
        for v in ev_raw.get("vehicles", []):
            mk_s = slugify((v.get("make") or {}).get("slug") or (v.get("make") or {}).get("name"))
            md_s = slugify((v.get("model") or {}).get("slug") or (v.get("model") or {}).get("name"))
            kw = (v.get("powertrain") or {}).get("system_power_kw")
            hp = int(round(float(kw) * 1.35962)) if kw else None
            bat = (v.get("battery") or {}).get("pack_capacity_kwh_net") or (v.get("battery") or {}).get("pack_capacity_kwh_gross")
            dc = ((v.get("charging") or {}).get("dc") or {}).get("max_power_kw")
            wltp = None
            for r in (v.get("range") or {}).get("rated") or []:
                if r.get("cycle") == "wltp" and r.get("range_km"):
                    wltp = float(r["range_km"])
                    break
            if hp:
                ev_bilgi.setdefault((mk_s, md_s), []).append({"hp": hp, "bat": bat, "dc": dc, "wltp": wltp})

    # Zip'ten ham nesilleri kanonik (marka_slug, model_slug) altında topla
    kabul_markalar = {m[0] for m in KAPSAMLI_MARKALAR}
    toplanan: dict[str, dict[str, dict[str, Any]]] = {}

    with zipfile.ZipFile(zip_yolu, "r") as zf:
        for fn in sorted(n for n in zf.namelist() if n.startswith("json/") and n.endswith(".json") and not n.endswith("all.json")):
            d = json.loads(zf.read(fn))
            stem = slugify(d.get("group") or Path(fn).stem)
            marka_slug = ZIP_MARKA_ESLEME.get(stem, stem)
            if marka_slug not in kabul_markalar:
                continue

            for mk in d.get("makes", []):
                for md in mk.get("models", []):
                    kanonik = model_kanonik(marka_slug, md.get("name") or "")
                    if not kanonik:
                        continue
                    m_slug, m_ad = kanonik

                    for gn in md.get("generations", []):
                        ys = gn.get("yearStart")
                        ye = gn.get("yearEnd")
                        if not isinstance(ys, int) or ys < 1985 or ys > 2026:
                            continue
                        if ye is not None and ye < 1996:
                            continue
                        engines = gn.get("engines") or []
                        if not engines:
                            continue

                        g_govde = govde_esle(gn.get("name"), gn.get("bodyType"), m_slug)
                        m_kayit = toplanan.setdefault(marka_slug, {}).setdefault(
                            m_slug, {"ad": m_ad, "nesiller": []}
                        )
                        m_kayit["nesiller"].append({
                            "raw_name": gn.get("name") or m_ad,
                            "yil_baslangic": max(ys, 1996) if ys < 1996 else ys,
                            "yil_bitis": ye,
                            "govde": g_govde,
                            "engines": engines,
                        })

    # Ek ticari / güncel Türkiye modelleri
    for ek in EK_TURKIYE_MODELLERI:
        mk_s = ek["marka"]
        m_slug = ek["slug"]
        m_obj = mevcut_marka_sozluk.setdefault(mk_s, {
            "slug": mk_s,
            "ad": dict(KAPSAMLI_MARKALAR)[mk_s],
            "sira": len(veri["markalar"]) + 1,
            "modeller": [],
        })
        if m_obj not in veri["markalar"]:
            veri["markalar"].append(m_obj)
        if any(x["slug"] == m_slug for x in m_obj["modeller"]):
            continue
        nesiller_ek = []
        for ns in ek["nesiller"]:
            motorlar_ek = []
            for mt in ns["motorlar"]:
                if mt["slug"] in gorulen_motor_sluglari:
                    continue
                gorulen_motor_sluglari.add(mt["slug"])
                motorlar_ek.append(dict(mt))
            if motorlar_ek:
                nesiller_ek.append({**ns, "motorlar": motorlar_ek})
        if nesiller_ek:
            m_obj["modeller"].append({
                "slug": m_slug,
                "ad": ek["ad"],
                "sira": len(m_obj["modeller"]) + 1,
                "nesiller": nesiller_ek,
            })

    # Kanonik toplanan modelleri ağaca işle
    for sira_idx, (mk_slug, mk_ad) in enumerate(KAPSAMLI_MARKALAR, start=1):
        marka = mevcut_marka_sozluk.get(mk_slug)
        if marka is None:
            marka = {"slug": mk_slug, "ad": mk_ad, "sira": sira_idx, "modeller": []}
            veri["markalar"].append(marka)
            mevcut_marka_sozluk[mk_slug] = marka
        else:
            marka["ad"] = mk_ad
            marka["sira"] = sira_idx
            marka.pop("yayinda", None)

        mevcut_modeller = {m["slug"]: m for m in marka["modeller"]}
        for m_slug, m_info in sorted(toplanan.get(mk_slug, {}).items()):
            # Mevcut modelleri (ilk 100 liste dahil) AYNEN koru
            if m_slug in mevcut_modeller:
                continue

            # Nesilleri yıllara göre grupla (aynı döneme ait Sedan/Estate/AMG'leri birleştir)
            ham_nesiller = sorted(m_info["nesiller"], key=lambda x: x["yil_baslangic"])
            gruplar: list[dict[str, Any]] = []
            for h in ham_nesiller:
                if gruplar and abs(h["yil_baslangic"] - gruplar[-1]["yil_baslangic"]) <= 2:
                    g = gruplar[-1]
                    if h["yil_bitis"] and (g["yil_bitis"] is None or h["yil_bitis"] > g["yil_bitis"]):
                        g["yil_bitis"] = h["yil_bitis"]
                    if h["yil_bitis"] is None:
                        g["still_active"] = True
                    g["govdeler"].add(h["govde"])
                    g["engines"].extend(h["engines"])
                else:
                    gruplar.append({
                        "yil_baslangic": h["yil_baslangic"],
                        "yil_bitis": h["yil_bitis"],
                        "still_active": h["yil_bitis"] is None,
                        "govdeler": {h["govde"]},
                        "engines": list(h["engines"]),
                    })

            # En güncel 4 nesli tut
            gruplar = gruplar[-4:]
            nesiller_out: list[dict[str, Any]] = []
            for gi, g in enumerate(gruplar):
                ys = g["yil_baslangic"]
                ye = None if (gi == len(gruplar) - 1 and g["still_active"]) else g["yil_bitis"]
                if gi < len(gruplar) - 1:
                    sonraki_ys = gruplar[gi + 1]["yil_baslangic"]
                    if ye is None or ye > sonraki_ys:
                        ye = max(ys, sonraki_ys)
                if ye is not None and ye < ys:
                    ye = ys

                n_slug = f"{m_slug}-{ys}"
                n_ad = f"{m_info['ad']} ({ys})"

                # Temsilci 4 farklı motor seç
                secilen_motorlar: list[dict[str, Any]] = []
                gorulen_kovalar: set[tuple[Any, ...]] = set()
                for eng in g["engines"]:
                    specs = eng.get("specs") or {}
                    label = eng.get("label") or ""
                    yakit = yakit_esle(eng.get("fuelType"), label)
                    hp = eng.get("powerHp")
                    cc = eng.get("displacementCc")
                    if not isinstance(hp, int):
                        m_kw = re.search(r"(\d+(?:[.,]\d+)?)\s*kw\b", label, flags=re.IGNORECASE)
                        if m_kw:
                            hp = int(round(float(m_kw.group(1).replace(",", ".")) * 1.35962))
                    if not isinstance(hp, int) or hp < 40 or hp > 750:
                        continue
                    sanziman = sanziman_esle(eng.get("transmission"), label, specs.get("TRANSMISSION SPECS / Gearbox"))
                    litre_kova = round((cc or 0) / 100)
                    hp_kova = round(hp / 15) * 15
                    kova = (yakit, litre_kova, hp_kova, sanziman or "manuel")
                    if kova in gorulen_kovalar:
                        continue
                    gorulen_kovalar.add(kova)

                    aile = aile_esle(yakit, cc, label, mk_slug)
                    if aile not in aile_sozluk:
                        continue

                    taban_slug = f"{mk_slug}-{m_slug}-{ys}-{slugify(aile)}-{hp}"
                    if sanziman in ("otomatik", "cvt", "edc"):
                        taban_slug = f"{taban_slug}-{sanziman[:3]}"
                    if taban_slug in gorulen_motor_sluglari:
                        sayac = 2
                        while f"{taban_slug}-{sayac}" in gorulen_motor_sluglari:
                            sayac += 1
                        taban_slug = f"{taban_slug}-{sayac}"
                    gorulen_motor_sluglari.add(taban_slug)

                    degerler: list[dict[str, str]] = []
                    tork = eng.get("torqueNm")
                    if isinstance(tork, int) and 60 <= tork <= 1200:
                        degerler.append({"anahtar": "tork", "deger": str(tork), "birim": "Nm", "kaynak": GOR3A_KAYNAK})

                    fc = specs.get("ENGINE SPECS / Fuel capacity")
                    if fc:
                        m_l = re.search(r"(\d+(?:[.,]\d+)?)\s*(?:l|lt|liter|litre)\b", str(fc), flags=re.IGNORECASE)
                        if m_l:
                            depo = float(m_l.group(1).replace(",", "."))
                            if 25 <= depo <= 130:
                                degerler.append({"anahtar": "yakit_deposu", "deger": f"{depo:g}", "birim": "L", "kaynak": GOR3A_KAYNAK})

                    lastik = specs.get("TIRES SPECS / Tire Size")
                    if lastik and isinstance(lastik, str) and len(lastik) <= 32:
                        degerler.append({"anahtar": "lastik_olcusu", "deger": lastik.strip(), "kaynak": GOR3A_KAYNAK})

                    if yakit == "elektrik":
                        aday_ev = [
                            x for x in ev_bilgi.get((mk_slug, slugify(m_slug)), [])
                            if abs(x["hp"] - hp) <= 20
                        ]
                        if aday_ev:
                            en_y = min(aday_ev, key=lambda x: abs(x["hp"] - hp))
                            if en_y.get("bat"):
                                degerler.append({"anahtar": "batarya_net", "deger": f"{float(en_y['bat']):g}", "birim": "kWh", "kaynak": OPENEV_KAYNAK})
                            if en_y.get("dc"):
                                degerler.append({"anahtar": "dc_sarj_maks", "deger": f"{float(en_y['dc']):g}", "birim": "kW", "kaynak": OPENEV_KAYNAK})
                            if en_y.get("wltp"):
                                degerler.append({"anahtar": "wltp_menzil", "deger": f"{int(round(en_y['wltp']))}", "birim": "km", "kaynak": OPENEV_KAYNAK})

                    motor_kayit: dict[str, Any] = {
                        "slug": taban_slug,
                        "ad": motor_gorunen_ad(yakit, cc, hp, sanziman, label),
                        "aile": aile,
                        "guc_hp": hp,
                    }
                    if sanziman:
                        motor_kayit["sanziman"] = sanziman
                    if degerler:
                        motor_kayit["degerler"] = degerler
                    secilen_motorlar.append(motor_kayit)
                    if len(secilen_motorlar) >= 4:
                        break

                if secilen_motorlar:
                    ns_obj: dict[str, Any] = {
                        "slug": n_slug,
                        "ad": n_ad,
                        "yil_baslangic": ys,
                        "govde": sorted(g["govdeler"]),
                        "motorlar": secilen_motorlar,
                    }
                    if ye is not None:
                        ns_obj["yil_bitis"] = ye
                    nesiller_out.append(ns_obj)

            if nesiller_out:
                marka["modeller"].append({
                    "slug": m_slug,
                    "ad": m_info["ad"],
                    "sira": len(marka["modeller"]) + 1,
                    "nesiller": nesiller_out,
                })

    # Markaları sira alanına göre sırala
    veri["markalar"].sort(key=lambda b: (b.get("sira") or 999, b["slug"]))

    # Tüm mevcut ve yeni nesillerde yıl sınırlarını garanti et (year_options.dart güvenliği)
    for b in veri["markalar"]:
        b.pop("yayinda", None)
        for m in b["modeller"]:
            m.pop("yayinda", None)
            ns_list = m["nesiller"]
            ns_sorted = sorted(ns_list, key=lambda x: x["yil_baslangic"])
            for i, ns in enumerate(ns_sorted):
                if i < len(ns_sorted) - 1:
                    sonraki_ys = ns_sorted[i + 1]["yil_baslangic"]
                    if ns.get("yil_bitis") is None or ns["yil_bitis"] > sonraki_ys:
                        ns["yil_bitis"] = max(ns["yil_baslangic"], sonraki_ys)
                if ns.get("yil_bitis") is not None and ns["yil_bitis"] < ns["yil_baslangic"]:
                    ns["yil_bitis"] = ns["yil_baslangic"]

    # marka_model_katalogu SQLite özeti
    katalog_satirlari: list[dict[str, Any]] = []
    for b in veri["markalar"]:
        for m in b["modeller"]:
            ys_list = [n["yil_baslangic"] for n in m["nesiller"]]
            ye_list = [n.get("yil_bitis") for n in m["nesiller"]]
            govdeler = sorted({g for n in m["nesiller"] for g in n.get("govde", [])})
            motor_sayisi = sum(len(n["motorlar"]) for n in m["nesiller"])
            katalog_satirlari.append({
                "marka_slug": b["slug"],
                "marka_ad": b["ad"],
                "model_slug": m["slug"],
                "model_ad": m["ad"],
                "yil_baslangic": min(ys_list) if ys_list else None,
                "yil_bitis": None if any(y is None for y in ye_list) else max(ye_list),
                "nesil_sayisi": len(m["nesiller"]),
                "motor_sayisi": motor_sayisi,
                "govdeler": ",".join(govdeler),
                "kaynak": GOR3A_KAYNAK,
            })

    return veri, katalog_satirlari


def main() -> int:
    from ilk100_uygula import araclar_yaml_yaz

    mevcut = yaml.safe_load(ARACLAR_YAML.read_text(encoding="utf-8"))
    veri, katalog = kapsamli_agac_olustur(mevcut)
    ARACLAR_YAML.write_text(araclar_yaml_yaz(veri), encoding="utf-8")

    toplam_motor = sum(k["motor_sayisi"] for k in katalog)
    mb = next(b for b in veri["markalar"] if b["slug"] == "mercedes-benz")
    print(f"content/araclar.yaml güncellendi: {len(veri['markalar'])} marka, {len(katalog)} model, {toplam_motor} motor")
    print(f"Mercedes-Benz ({len(mb['modeller'])} model): {[m['ad'] for m in mb['modeller']]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
