#!/usr/bin/env python3
"""Çok satan modellerin eksik (çoğu eski) nesillerini content/araclar.yaml dosyasına ekler.

`kapsamli_katalog.py` ilk 100 modeli olduğu gibi koruduğu için bu modellerde yalnız son nesil vardı.
Bu betik aşağıdaki elle seçilmiş nesil tablosunu okur, motorları `otomotiv_kaynak.sqlite` içindeki
`arac_motorlari` tablosundan alır.

Kurallar:
- Mevcut marka, model, nesil ve motor kayıtlarına DOKUNULMAZ; yalnız yeni nesil eklenir.
- Betik yeniden çalıştırılabilir: var olan nesil slug'ı atlanır.
- Tork, depo ve lastik ölçüsü yalnız kaynakta tek bir değer varsa yazılır; tahmin yoktur.
"""

from __future__ import annotations

import collections
import re
import sqlite3
import sys
from typing import Any

import yaml

from ilk100_uygula import araclar_yaml_yaz
from kapsamli_katalog import ARACLAR_YAML, DB_YOLU, GOR3A_KAYNAK, aile_esle, slugify

# marka/model | nesil slug | görünen ad | yıl aralığı | kaynak markası:kaynak modelleri (virgüllü)
#   | kaynak nesil başlangıç yılları (dahil) | (isteğe bağlı) atılacak kaynak nesil/model deseni
# Yıl sonu "-" ise üretim sürüyor demektir.
NESILLER = """
renault/clio | clio-3 | Clio 3 | 2005-2012 | renault:clio | 2006-2009
renault/clio | clio-2 | Clio 2 | 2001-2005 | renault:clio | 2001-2003
renault/megane | megane-3 | Megane 3 | 2008-2016 | renault:megane | 2008-2014 | Cabriolet \\(2006
renault/megane | megane-2 | Megane 2 | 2002-2009 | renault:megane | 2002-2006
renault/megane | megane-1 | Megane 1 | 1999-2002 | renault:megane | 1999-1999
renault/captur | captur-1 | Captur 1 | 2013-2019 | renault:captur | 2013-2017
renault/symbol | symbol-2 | Symbol 2 | 2008-2013 | renault:clio-symbol-thalia | 2008-2008
renault/symbol | clio-symbol | Clio Symbol | 2000-2008 | renault:clio-symbol-thalia | 2000-2002
renault/kangoo | kangoo-2 | Kangoo 2 | 2008-2020 | renault:kangoo | 2008-2008
renault/kangoo | kangoo-1 | Kangoo 1 | 1997-2008 | renault:kangoo | 1997-2006
fiat/doblo | doblo-2010 | Doblo (2010) | 2010-2015 | fiat:doblo | 2010-2010
fiat/doblo | doblo-1 | Doblo (2001) | 2001-2010 | fiat:doblo | 2001-2005
toyota/corolla | corolla-e170 | Corolla (E170) | 2013-2019 | toyota:corolla | 2013-2016 | ^Corolla \\(
toyota/corolla | corolla-e150 | Corolla (E150) | 2007-2013 | toyota:corolla | 2007-2010
toyota/corolla | corolla-e120 | Corolla (E120) | 2002-2007 | toyota:corolla | 2002-2004
toyota/corolla | corolla-e110 | Corolla (E110) | 1997-2002 | toyota:corolla | 1997-2000
toyota/corolla | corolla-verso | Corolla Verso | 2002-2009 | toyota:corolla-verso | 2002-2009
toyota/yaris | yaris-3 | Yaris 3 | 2011-2020 | toyota:yaris | 2011-2018
toyota/yaris | yaris-2 | Yaris 2 | 2006-2011 | toyota:yaris,yaris-ts | 2006-2008
toyota/yaris | yaris-1 | Yaris 1 | 1999-2005 | toyota:yaris,yaris-verso | 1999-2003
toyota/hilux | hilux-7 | Hilux 7 | 2005-2015 | toyota:hilux,hilux-extra-cab | 2005-2011
volkswagen/golf | golf-7 | Golf 7 | 2012-2020 | volkswagen:golf,golf-variant,golf-r,golf-r-variant,golf-gtd-variant,golf-alltrack,golf-sportsvan,e-golf | 2012-2018
volkswagen/golf | golf-6 | Golf 6 | 2008-2012 | volkswagen:golf,golf-variant,golf-r,golf-plus,golf-cabrio | 2008-2011
volkswagen/golf | golf-5 | Golf 5 | 2003-2008 | volkswagen:golf,golf-variant,golf-r,golf-plus | 2003-2007
volkswagen/golf | golf-4 | Golf 4 | 1997-2003 | volkswagen:golf,golf-variant,golf-r,golf-cabrio | 1997-2002
volkswagen/polo | polo-5 | Polo 5 | 2009-2017 | volkswagen:polo,polo-gti | 2009-2014
volkswagen/polo | polo-4 | Polo 4 | 2001-2009 | volkswagen:polo,polo-gti | 2001-2006
volkswagen/polo | polo-3 | Polo 3 | 1999-2001 | volkswagen:polo,polo-variant | 1997-2000
volkswagen/passat | passat-b7 | Passat B7 | 2010-2015 | volkswagen:passat,passat-variant,passat-alltrack | 2010-2012 | ^Passat \\(2012
volkswagen/passat | passat-b6 | Passat B6 | 2005-2010 | volkswagen:passat,passat-variant,passat-r | 2005-2009
volkswagen/passat | passat-b5 | Passat B5 | 1996-2005 | volkswagen:passat,passat-variant | 1996-2000
volkswagen/tiguan | tiguan-3 | Tiguan 3 | 2024- | volkswagen:tiguan | 2023-2026
volkswagen/tiguan | tiguan-1 | Tiguan 1 | 2008-2016 | volkswagen:tiguan | 2008-2011
volkswagen/caddy | caddy-3 | Caddy 3 | 2005-2016 | volkswagen:caddy | 2005-2010
volkswagen/jetta | jetta-5 | Jetta 5 | 2005-2011 | volkswagen:jetta-vento-bora | 2005-2008
volkswagen/jetta | bora | Bora | 1998-2005 | volkswagen:jetta-vento-bora | 1998-1999
hyundai/i20 | i20-2 | i20 (2. nesil) | 2014-2020 | hyundai:i20,i20-active | 2014-2018
hyundai/i20 | i20-1 | i20 (1. nesil) | 2009-2014 | hyundai:i20 | 2009-2009
hyundai/i10 | i10-2 | i10 (2. nesil) | 2013-2019 | hyundai:i10 | 2013-2016
hyundai/i10 | i10-1 | i10 (1. nesil) | 2008-2013 | hyundai:i10 | 2008-2008
hyundai/tucson | tucson-3 | Tucson (3. nesil) | 2015-2020 | hyundai:ix35-tucson | 2016-2018
hyundai/tucson | tucson-ix35 | ix35 | 2009-2015 | hyundai:ix35-tucson | 2009-2013
hyundai/tucson | tucson-1 | Tucson (1. nesil) | 2004-2009 | hyundai:ix35-tucson | 2004-2004
hyundai/elantra | elantra-6 | Elantra (6. nesil) | 2016-2020 | hyundai:elantra | 2016-2017
hyundai/elantra | elantra-5 | Elantra (5. nesil) | 2010-2016 | hyundai:elantra | 2010-2014 | Coupe
hyundai/elantra | elantra-4 | Elantra (4. nesil) | 2006-2010 | hyundai:elantra | 2006-2006
hyundai/elantra | elantra-3 | Elantra (3. nesil) | 2000-2006 | hyundai:elantra | 2000-2003
hyundai/accent-blue | accent-era | Accent Era | 2006-2011 | hyundai:accent | 2006-2006
hyundai/accent-blue | accent-admire | Accent Admire | 2003-2006 | hyundai:accent | 2003-2003
hyundai/accent-blue | accent-1999 | Accent (1999) | 1999-2003 | hyundai:accent | 1999-1999
dacia/duster | duster-1 | Duster 1 | 2010-2018 | dacia:duster | 2010-2013
dacia/sandero | sandero-2 | Sandero 2 | 2012-2020 | dacia:sandero,sandero-stepway | 2012-2016
dacia/sandero | sandero-1 | Sandero 1 | 2008-2012 | dacia:sandero,sandero-stepway | 2008-2009
opel/corsa | corsa-e | Corsa E | 2014-2019 | opel:corsa,corsa-opc | 2014-2015
opel/corsa | corsa-d | Corsa D | 2006-2014 | opel:corsa,corsa-opc | 2006-2010
opel/corsa | corsa-c | Corsa C | 2000-2006 | opel:corsa | 2000-2003
opel/astra | astra-k | Astra K | 2015-2021 | opel:astra,astra-sports-tourer | 2015-2019
opel/astra | astra-h | Astra H | 2004-2010 | opel:astra,astra-caravan,astra-opc,astra-twin-top | 2004-2007
opel/astra | astra-g | Astra G | 1998-2004 | opel:astra,astra-caravan,astra-opc | 1998-2002
opel/mokka | mokka-a | Mokka A | 2012-2019 | opel:mokka | 2012-2016
opel/combo | combo-d | Combo D | 2011-2018 | opel:combo | 2011-2011
opel/combo | combo-c | Combo C | 2001-2011 | opel:combo | 2001-2001
peugeot/2008 | 2008-1 | 2008 (1. nesil) | 2013-2019 | peugeot:2008 | 2013-2016
peugeot/208 | 208-1 | 208 (1. nesil) | 2012-2019 | peugeot:208,208-gti | 2012-2015
peugeot/3008 | 3008-1 | 3008 (1. nesil) | 2009-2016 | peugeot:3008 | 2009-2013
peugeot/308 | 308-2 | 308 (2. nesil) | 2013-2021 | peugeot:308 | 2013-2017
peugeot/308 | 308-1 | 308 (1. nesil) | 2008-2013 | peugeot:308,308-cc | 2008-2011
honda/civic | civic-10 | Civic (10. nesil) | 2016-2021 | honda:civic,civic-type-r | 2016-2019 | US
honda/civic | civic-9 | Civic (9. nesil) | 2012-2016 | honda:civic,civic-type-r,civic-tourer | 2012-2015 | US
honda/civic | civic-8 | Civic (8. nesil) | 2005-2012 | honda:civic,civic-type-r | 2005-2009 | US
honda/civic | civic-7 | Civic (7. nesil) | 2000-2005 | honda:civic,civic-type-r | 2000-2003 | US
honda/civic | civic-6 | Civic (6. nesil) | 1995-2000 | honda:civic | 1995-1997 | US
honda/hr-v | hr-v-2 | HR-V (2. nesil) | 2015-2021 | honda:hr-v | 2014-2018
honda/hr-v | hr-v-1 | HR-V (1. nesil) | 1999-2006 | honda:hr-v | 1999-2001
ford/focus | focus-3 | Focus (3. nesil) | 2011-2018 | ford:focus-us,focus-st,focus-rs | 2011-2016 | US \\(
ford/focus | focus-2 | Focus (2. nesil) | 2004-2011 | ford:focus-us,focus-st,focus-rs,focus-cc | 2004-2008 | US \\(
ford/focus | focus-1 | Focus (1. nesil) | 1998-2004 | ford:focus-us,focus-rs | 1998-2002 | US \\(
ford/fiesta | fiesta-6 | Fiesta (6. nesil) | 2008-2017 | ford:fiesta,fiesta-st | 2008-2016
ford/fiesta | fiesta-5 | Fiesta (5. nesil) | 2002-2008 | ford:fiesta | 2002-2005
ford/fiesta | fiesta-4 | Fiesta (4. nesil) | 1999-2002 | ford:fiesta | 1999-1999
ford/kuga | kuga-2 | Kuga 2 | 2012-2019 | ford:kuga | 2012-2016
ford/kuga | kuga-1 | Kuga 1 | 2008-2012 | ford:kuga | 2008-2008
ford/tourneo-connect | tourneo-connect-2 | Tourneo Connect (2. nesil) | 2013-2022 | ford:tourneo | 2013-2013
ford/tourneo-connect | tourneo-connect-1 | Tourneo Connect (1. nesil) | 2003-2013 | ford:tourneo | 2003-2009
mercedes-benz/c-serisi | c-serisi-w205 | C Serisi (W205) | 2014-2021 | mercedes-benz:mercedes-benz-c-klasse,mercedes-benz-c-class,mercedes-benz-c-klasse-and-predecessors,mercedes-benz-c-klasse-t-modell | 2014-2018
mercedes-benz/c-serisi | c-serisi-w204 | C Serisi (W204) | 2007-2014 | mercedes-benz:mercedes-benz-c-klasse,mercedes-benz-c-klasse-and-predecessors,mercedes-benz-c-klasse-t-modell | 2007-2011
mercedes-benz/c-serisi | c-serisi-w203 | C Serisi (W203) | 2000-2007 | mercedes-benz:mercedes-benz-c-klasse-and-predecessors,mercedes-benz-c-klasse-t-modell | 2000-2004
bmw/3-serisi | 3-serisi-f30 | 3 Serisi (F30) | 2012-2019 | bmw:3-series,3-series-gran-turismo | 2012-2016
bmw/3-serisi | 3-serisi-e90 | 3 Serisi (E90) | 2005-2012 | bmw:3-series | 2005-2010
bmw/3-serisi | 3-serisi-e46 | 3 Serisi (E46) | 1998-2005 | bmw:3-series,3-series-compact | 1998-2003
bmw/5-serisi | 5-serisi-g60 | 5 Serisi (G60) | 2023- | bmw:5-series | 2023-2026
bmw/5-serisi | 5-serisi-f10 | 5 Serisi (F10) | 2010-2017 | bmw:5-series,5-series-gran-turismo | 2009-2013
bmw/5-serisi | 5-serisi-e60 | 5 Serisi (E60) | 2003-2010 | bmw:5-series | 2003-2007
bmw/5-serisi | 5-serisi-e39 | 5 Serisi (E39) | 1995-2003 | bmw:5-series | 1995-2000
audi/a3 | a3-8v | A3 (8V) | 2012-2020 | audi:a3,s3 | 2012-2017
audi/a3 | a3-8p | A3 (8P) | 2003-2012 | audi:a3,s3 | 2003-2010
audi/a3 | a3-8l | A3 (8L) | 1996-2003 | audi:a3,s3 | 1996-2001
seat/leon | leon-3 | Leon 3 | 2012-2020 | seat:leon,leon-st,leon-cupra | 2012-2015
seat/leon | leon-2 | Leon 2 | 2005-2012 | seat:leon,leon-cupra | 2005-2009
seat/leon | leon-1 | Leon 1 | 2000-2005 | seat:leon,leon-cupra | 2000-2001
skoda/octavia | octavia-3 | Octavia 3 | 2013-2020 | skoda:skoda-octavia,skoda-octavia-combi,skoda-octavia-rs | 2013-2017
skoda/octavia | octavia-2 | Octavia 2 | 2004-2013 | skoda:skoda-octavia,skoda-octavia-combi,skoda-octavia-rs | 2004-2009
skoda/octavia | octavia-1 | Octavia 1 | 1997-2004 | skoda:skoda-octavia,skoda-octavia-combi,skoda-octavia-rs | 1997-2002
skoda/superb | superb-4 | Superb 4 | 2024- | skoda:skoda-superb | 2023-2026
skoda/superb | superb-2 | Superb 2 | 2008-2015 | skoda:skoda-superb | 2008-2013
skoda/superb | superb-1 | Superb 1 | 2002-2008 | skoda:skoda-superb | 2002-2006
kia/sportage | sportage-4 | Sportage 4 | 2015-2021 | kia:sportage | 2015-2018
kia/sportage | sportage-3 | Sportage 3 | 2010-2015 | kia:sportage | 2010-2013
kia/sportage | sportage-2 | Sportage 2 | 2004-2010 | kia:sportage | 2004-2008
kia/picanto | picanto-2 | Picanto 2 | 2011-2017 | kia:picanto | 2011-2015
kia/picanto | picanto-1 | Picanto 1 | 2004-2011 | kia:picanto | 2004-2007
kia/ceed | ceed-2 | Ceed 2 | 2012-2018 | kia:cee-d,cee-d-sw,ceed | 2012-2015
kia/ceed | ceed-1 | Ceed 1 | 2007-2012 | kia:cee-d,cee-d-sw,ceed | 2007-2009
nissan/qashqai | qashqai-1 | Qashqai 1 | 2007-2013 | nissan:qashqai | 2007-2010
nissan/juke | juke-1 | Juke 1 | 2010-2019 | nissan:juke,juke-nismo | 2010-2013
nissan/x-trail | x-trail-3 | X-Trail 3 | 2014-2022 | nissan:x-trail | 2014-2017
nissan/x-trail | x-trail-2 | X-Trail 2 | 2007-2014 | nissan:x-trail | 2007-2007
nissan/x-trail | x-trail-1 | X-Trail 1 | 2001-2007 | nissan:x-trail | 2001-2003
citroen/berlingo | berlingo-2 | Berlingo 2 | 2008-2018 | citroen:citroen-berlingo | 2008-2015
citroen/berlingo | berlingo-1 | Berlingo 1 | 1996-2008 | citroen:citroen-berlingo | 1996-2006
citroen/c3 | c3-2 | C3 (2. nesil) | 2009-2016 | citroen:citroen-c3 | 2009-2013
citroen/c3 | c3-1 | C3 (1. nesil) | 2002-2009 | citroen:citroen-c3 | 2002-2005
citroen/c4 | c4-2 | C4 (2. nesil) | 2010-2018 | citroen:citroen-c4 | 2010-2010
citroen/c4 | c4-1 | C4 (1. nesil) | 2004-2010 | citroen:citroen-c4 | 2004-2008
"""

# Motor adından atılan donanım, çekiş ve paket sözcükleri; kalan ad "1.6 TDI", "320d", "1.5 dCi" gibidir.
_ATILAN = re.compile(
    r"\b(fwd|awd|rwd|4x4|4wd|2wd|qu?attro|xdrive|4motion|4matic|syncro|start\s*(?:/|&)\s*stop|eco2?|energy|"
    r"blue\s*drive|blue|bluemotion|bmt|efficient\s*dynamics|econetic|ecoflex|blueef+iciency|cod|act|opf|isg|"
    r"scr|fap|pd|lion|xe[rp]|gli|gls|gsi|gsl|5tm|5m|i-4|gtdi|special|edition|ultra|g-?tronic|pp|cvvt|vtvt|dual|petrol|iv|"
    r"sport compressor|\d+v5|48v)\b",
    re.IGNORECASE,
)
_VITES = re.compile(r"\b(\d{1,2}\s?-?(?:MT|AT|DSG|DCT)|e?-?CVT|EDC|ASG|AMT)\b", re.IGNORECASE)
_YAZIM = {
    "dci": "dCi", "cci": "dCi", "ldci": "dCi", "tce": "TCe", "tdi": "TDI", "tdie": "TDI", "bluetdi": "TDI",
    "tsi": "TSI", "etsi": "eTSI", "ecotsi": "TSI", "fsi": "FSI", "tfsi": "TFSI", "sdi": "SDI", "hdi": "HDi",
    "hdif": "HDi", "e-hdi": "e-HDi", "ehdi": "e-HDi", "bluehdi": "BlueHDi", "cdti": "CDTI", "dti": "DTI",
    "di": "DI", "td": "TD", "cdi": "CDI", "tdci": "TDCi", "tddi": "TDDi", "crdi": "CRDi", "cdri": "CRDi",
    "gdi": "GDi", "t-gdi": "T-GDi", "turbo-gdi": "T-GDi", "mpi": "MPi", "vti": "VTi", "thp": "THP",
    "e-thp": "THP", "puretech": "PureTech", "vvti": "VVT-i", "vvt-i": "VVT-i", "vvtl-i": "VVTL-i",
    "d-4d": "D-4D", "d4-d": "D-4D", "d-cat": "D-CAT", "ecotec": "Ecotec", "ecoboost": "EcoBoost",
    "jtd": "JTD", "multijet": "Multijet", "bifuel": "BiFuel", "tivct": "Ti-VCT", "tivc": "Ti-VCT",
    "ti-vct": "Ti-VCT", "i-cdt": "i-CTDi", "i-cdti": "i-CTDi", "hybrid": "Hybrid", "gpl": "LPG",
    "turbo": "Turbo", "biturbo": "BiTurbo", "dsl": "Dizel", "d": "Dizel", "phev": "PHEV", "mhev": "MHEV",
    "16v": "16V", "8v": "8V", "12v": "12V", "20vt": "20V Turbo",
}
_DIZEL = re.compile(
    r"dizel|diesel|\bdsl\b|dci|(?<!g)tdi|sdi|hdi|cdti|dti|cdi|tdci|tddi|crdi|cdri|d-?4-?d|d-cat|jtd|multijet|"
    r"dtec|ctdi|i-cdt|blu\w*tec\b|\btd\b|\d(?!wd)[a-z]{0,2}ds?\b",
    re.IGNORECASE,
)
_BENZIN = re.compile(
    r"\b(16v|8v|tce|tsi|tfsi|fsi|puretech|vti|thp|ecoboost|ecotec|ti-?vct|vvt-?i|valvematic|i-vtec|(?:t-|turbo[- ])?gdi)\b",
    re.IGNORECASE,
)
# Türkiye'de satılmayan yakıtlar (doğal gaz, etanol), ABD'ye özel sürümler ve kaynakta yakıtı çelişkili olanlar.
_ALINMAZ = re.compile(r"\b(tgi|ecofuel|g-tron|g-tec|aardgas|natural gas|bioflex|hiflex|hybrid4|328d|335is|350d)\b", re.I)
# (etiket, kaynaktaki yakıt): kaynakta hibrit yazan ama hibrit olmayan ya da dizel hibrit olan satırlar.
_YANLIS_YAKIT = {("2.0L 6AT AWD (200 HP)", "Hybrid Gasoline"), ("1.8L 5MT FWD (125 HP)", "Hybrid")}

# Teknoloji adı taşımayan motor adı: "1.4 90 hp", "1.4 Dizel 90 hp".
_YALIN_AD = re.compile(r"\d\.\d( Dizel)? \d+ hp")


def yakit_duzelt(etiket: str, kaynak_yakit: str, yakit: str | None) -> str | None:
    """Kaynaktaki yakıtı motor etiketiyle sınar; eklenmemesi gereken satır için `None` döner."""
    if not yakit or _ALINMAZ.search(etiket) or kaynak_yakit == "Ethanol" or (etiket, kaynak_yakit) in _YANLIS_YAKIT:
        return None
    lpg = re.search(r"\b(lpg|gpl)\b|bi-?fuel|LPG", etiket, re.IGNORECASE)
    if kaynak_yakit == "Natural Gas" and not re.search(r"lpg|gpl", etiket, re.IGNORECASE):
        return None
    if lpg:
        return "lpg"
    if yakit == "elektrik":
        return yakit
    if _DIZEL.search(etiket):
        return "dizel"
    if yakit == "dizel" and _BENZIN.search(etiket):
        return None
    # Hafif hibrit ve FlexiFuel motorların bakımı benzinli motorla aynıdır.
    if yakit == "hibrit" and (kaynak_yakit == "Mild Hybrid" or re.search("flexi", etiket, re.IGNORECASE)):
        return "benzin"
    return yakit


def _sinif_adi(etiket: str, marka: str) -> str | None:
    """BMW ve Mercedes'te motor, hacmiyle değil sınıf numarasıyla anılır: '320d', 'C 220 CDI'."""
    if marka == "bmw":
        if m := re.search(r"ActiveHybrid", etiket):
            return "ActiveHybrid"
        m = re.search(r"\b(M?)(\d{3})(?:x|C|t|s)?(i|d|e|ds)s?\b", etiket)
        return f"{m[1]}{m[2]}{m[3][0]}" if m else None
    if marka == "mercedes-benz":
        m = re.match(r"(?:C\s*)?(\d{2,3})\s?(d|e)?\b(?![.,]\d)", etiket)
        if not m:
            return None
        ek = ""
        for desen, yazi in (
            (r"hybrid", " Hybrid"), (r"blu\w*tec|bluetech", " BlueTEC"), (r"\bCDI\b", " CDI"), (r"\bCGI\b", " CGI"),
            (r"\bK\b|kompressor", " Kompressor"), (r"\bAMG\b", " AMG"),
        ):
            if re.search(desen, etiket, re.IGNORECASE):
                ek = f" BlueTEC{yazi}" if yazi == " Hybrid" and re.search("blue", etiket, re.I) else yazi
                break
        return f"C {m[1]}{' ' + m[2] if m[2] == 'e' else m[2] or ''}{ek}"
    return None


def motor_adi(etiket: str, cc: int | None, hp: int, yakit: str, sanziman: str | None, marka: str = "") -> str:
    """Kaynak etiketinden sade motor adı: '1.6L TDI Start/Stop 7AT FWD (105 HP)' -> '1.6 TDI 105 hp Otomatik'."""
    ad = _sinif_adi(etiket, marka)
    if ad is None:
        s = re.sub(r"\([^)]*\)", " ", etiket)
        s = _VITES.split(s)[0]
        s = re.sub(r"\bT(?:urbo)?[- ]GDI\b", "T-GDi", s, flags=re.IGNORECASE)
        s = re.sub(r"(\d[.,]\d+)\s*[lL](?![a-z])", r"\1 ", s)
        s = re.sub(r"(\d[.,]\d+)\s*[lL](?=eco)", r"\1 ", s)
        s = re.sub(r"(\d[.,]\d+)(16v)", r"\1 \2", s, flags=re.IGNORECASE)
        s = re.sub(r"(\d[.,]\d+)\s*([dD])\b", r"\1 d", s)
        s = re.sub(r"(\d[.,]\d+)i\b", r"\1", s)
        s = re.sub(r"(\d[.,]\d)\s*T\b", r"\1 Turbo", s)
        s = _ATILAN.sub(" ", s)
        s = re.sub(r"[/&,]+", " ", s)
        parca = [_YAZIM.get(p.lower(), p) for p in s.split() if re.search(r"\w", p)]
        # Hacim hep başta durur; hacmi olmayan ya da "180 TSI" gibi yanlış yazılmış etikette silindir hacmi kullanılır.
        hacim = next((p for p in parca if re.fullmatch(r"\d[.,]\d+", p)), None)
        hacim = f"{float(hacim.replace(',', '.')):.1f}" if hacim else (f"{cc / 1000:.1f}" if cc else "")
        kalan: list[str] = []
        for p in parca:
            if not re.fullmatch(r"[\d.,]+", p) and p not in kalan:
                kalan.append(p)
        if len(kalan) > 1 and any(_DIZEL.search(p) for p in kalan if p != "Dizel"):
            kalan = [p for p in kalan if p != "Dizel"]
        ad = " ".join([hacim, *kalan[:3]]).strip()
        if yakit == "dizel" and not _DIZEL.search(ad) and not re.search(r"\bDI\b", ad):
            ad += " Dizel"
    if yakit == "hibrit" and not re.search(r"hybrid|phev|mhev|\d ?e\b", ad, re.IGNORECASE):
        ad += " Hybrid"
    if yakit == "lpg" and not re.search(r"bifuel|lpg", ad, re.IGNORECASE):
        ad += " LPG"
    son = {"otomatik": " Otomatik", "cvt": " CVT", "edc": " EDC"}.get(sanziman or "", "")
    return f"{ad} {hp} hp{son}"


def _tek(degerler: list[Any]) -> Any | None:
    """Kaynaktaki satırlar aynı değeri veriyorsa o değer; çelişki varsa `None`."""
    s = {d for d in degerler if d not in (None, "", 0)}
    return next(iter(s)) if len(s) == 1 else None


def satirlari_oku(conn: sqlite3.Connection, marka: str, modeller: list[str], bas: int, son: int, haric: str | None):
    isaret = ",".join("?" * len(modeller))
    for r in conn.execute(
        f"""SELECT * FROM arac_motorlari
            WHERE make_slug = ? AND model_slug IN ({isaret}) AND gen_year_start BETWEEN ? AND ?
            ORDER BY id""",
        (marka, *modeller, bas, son),
    ):
        if haric and re.search(haric, r["generation"]):
            continue
        yield r


def motorlari_sec(satirlar: list[sqlite3.Row], marka: str, on_ek: str) -> list[dict[str, Any]]:
    """Aynı motorun gövde/çekiş çeşitlerini tek kayıtta toplar; benzinden dizele, küçükten büyüğe sıralar."""
    kova: dict[tuple[Any, ...], list[sqlite3.Row]] = collections.defaultdict(list)
    for r in satirlar:
        etiket, cc = r["engine_label"], r["displacement_cc"]
        yakit = yakit_duzelt(etiket, r["fuel_type"] or "", r["projectalpha_yakit"])
        hp = r["power_hp"]
        if yakit == "hibrit" and (m := re.search(r"\((\d{2,3}) HP\)", etiket)):
            hp = int(m[1])  # Kaynak sütunu yalnız içten yanmalı motorun gücünü verir; etikette toplam güç yazar.
        if yakit is None or not isinstance(hp, int) or not 40 <= hp <= 750 or (yakit != "elektrik" and not cc):
            continue
        anahtar = _sinif_adi(etiket, marka) or round((cc or 0) / 100)
        kova[(yakit, str(anahtar), hp, r["projectalpha_sanziman"] or "manuel")].append(r)

    # Kaynaklar arası 1-2 beygirlik yuvarlama farkı ayrı motor sayılmaz: satırı çok olan kalır.
    for k in sorted(kova, key=lambda k: (len(kova[k]), -k[2])):
        es = next((d for d in kova if d != k and (d[0], d[1], d[3]) == (k[0], k[1], k[3]) and abs(d[2] - k[2]) <= 2), None)
        if es:
            kova[es].extend(kova.pop(k))

    sira = {"benzin": 0, "lpg": 1, "hibrit": 2, "dizel": 3, "elektrik": 4}
    adaylar = []
    for (yakit, _, hp, sanziman), grup in sorted(
        kova.items(), key=lambda t: (sira[t[0][0]], t[1][0]["displacement_cc"] or 0, t[0][2], t[0][3] != "manuel")
    ):
        # En yalın etiket (Start/Stop, quattro gibi ekleri olmayan) motoru temsil eder.
        temsil = min(grup, key=lambda r: (len(r["engine_label"]), r["id"]))
        cc = temsil["displacement_cc"]
        if yakit == "elektrik":
            ad = f"Elektrikli {hp} hp"
        else:
            ad = motor_adi(temsil["engine_label"], cc, hp, yakit, sanziman, marka)
        adaylar.append((ad, yakit, cc, hp, sanziman, grup))

    cikti: list[dict[str, Any]] = []
    gorulen_ad: set[str] = set()
    for ad, yakit, cc, hp, sanziman, grup in adaylar:
        # "1.4 Dizel 90 hp", aynı hacim ve güçteki "1.4 D-4D 90 hp" ile aynı motordur; ayrıntılı ad kalır.
        if _YALIN_AD.match(ad) and any(
            not _YALIN_AD.match(d[0]) and d[1] == yakit and d[4] == sanziman
            and abs(d[3] - hp) <= 2 and abs(d[2] - cc) < 60
            for d in adaylar
        ):
            continue
        if ad in gorulen_ad:
            continue
        gorulen_ad.add(ad)
        motor: dict[str, Any] = {
            "slug": f"{on_ek}-{slugify(ad.replace('.', ''))}",
            "ad": ad,
            # Aile tablosunda LPG yoktur; benzinli motorla aynı ailede sayılır.
            "aile": aile_esle("benzin" if yakit == "lpg" else yakit, cc, ad, marka),
            "guc_hp": hp,
        }
        if yakit != "elektrik":
            motor["sanziman"] = sanziman
        degerler = []
        tork = _tek([r["torque_nm"] for r in grup])
        if isinstance(tork, int) and 60 <= tork <= 1200:
            degerler.append({"anahtar": "tork", "deger": str(tork), "birim": "Nm", "kaynak": GOR3A_KAYNAK})
        depo = _tek([round(float(r["fuel_capacity_l"])) if r["fuel_capacity_l"] else None for r in grup])
        if depo and 25 <= depo <= 130:
            degerler.append({"anahtar": "yakit_deposu", "deger": str(depo), "birim": "L", "kaynak": GOR3A_KAYNAK})
        lastik = _tek([(r["tire_size"] or "").strip() for r in grup])
        if lastik and len(lastik) <= 32:
            degerler.append({"anahtar": "lastik_olcusu", "deger": lastik, "kaynak": GOR3A_KAYNAK})
        if degerler:
            motor["degerler"] = degerler
        cikti.append(motor)
    return cikti


def govdeler(satirlar: list[sqlite3.Row], model: dict[str, Any]) -> list[str]:
    g = sorted({r["projectalpha_govde"] for r in satirlar if r["projectalpha_govde"]})
    return g or list(model["nesiller"][0].get("govde") or ["hatchback"])


def uygula(agac: dict[str, Any], conn: sqlite3.Connection) -> list[str]:
    """Ağaca eksik nesilleri ekler; eklenen 'marka/model/nesil' yollarını döndürür."""
    modeller = {f"{b['slug']}/{m['slug']}": (b, m) for b in agac["markalar"] for m in b["modeller"]}
    motor_sluglari = {
        e["slug"] for b in agac["markalar"] for m in b["modeller"] for n in m["nesiller"] for e in n["motorlar"]
    }
    eklenen: list[str] = []
    for satir in NESILLER.strip().splitlines():
        p = [x.strip() for x in satir.split(" | ")]
        yol, slug, ad, yillar, kaynak, araliklar = p[:6]
        haric = p[6] if len(p) > 6 else None
        marka, model = modeller[yol]
        if any(n["slug"] == slug for n in model["nesiller"]):
            continue
        k_marka, k_modeller = kaynak.split(":")
        a, z = (int(x) for x in araliklar.split("-"))
        satirlar = list(satirlari_oku(conn, k_marka, k_modeller.split(","), a, z, haric))
        motorlar = motorlari_sec(satirlar, marka["slug"], f"{marka['slug']}-{slug}")
        if not motorlar:
            raise ValueError(f"{yol}/{slug}: kaynakta motor bulunamadı")
        for m in motorlar:
            if m["slug"] in motor_sluglari:
                raise ValueError(f"motor slug çakışması: {m['slug']}")
            motor_sluglari.add(m["slug"])
        bas, _, son = yillar.partition("-")
        nesil: dict[str, Any] = {"slug": slug, "ad": ad, "yil_baslangic": int(bas)}
        if son:
            nesil["yil_bitis"] = int(son)
        nesil["govde"] = govdeler(satirlar, model)
        nesil["motorlar"] = motorlar
        model["nesiller"].append(nesil)
        # Nesiller yeniden eskiye sıralı durur; mevcutların kendi sırası bozulmaz.
        model["nesiller"].sort(key=lambda n: -n["yil_baslangic"])
        eklenen.append(f"{yol}/{slug} ({len(motorlar)})")
    return eklenen


def main() -> int:
    agac = yaml.load(ARACLAR_YAML.read_text(encoding="utf-8"), Loader=yaml.CSafeLoader)
    conn = sqlite3.connect(f"file:{DB_YOLU}?mode=ro", uri=True)
    conn.row_factory = sqlite3.Row
    try:
        eklenen = uygula(agac, conn)
    finally:
        conn.close()
    if eklenen:
        ARACLAR_YAML.write_text(araclar_yaml_yaz(agac), encoding="utf-8")
    print(f"{len(eklenen)} nesil eklendi")
    for e in eklenen:
        print("  ", e)
    return 0


if __name__ == "__main__":
    sys.exit(main())
