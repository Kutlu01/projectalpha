/// SQL metin değişmezi. `standard_conforming_strings` açık olduğundan yalnızca `'` kaçırılır.
String sqlMetin(String? s) => s == null ? 'null' : "'${s.replaceAll("'", "''")}'";

String sqlSayi(int? n) => n == null ? 'null' : '$n';

String sqlMantik(bool b) => b ? 'true' : 'false';

/// `array['a','b']::text[]`
String sqlDizi(Iterable<String> l) => 'array[${l.map(sqlMetin).join(',')}]::text[]';
