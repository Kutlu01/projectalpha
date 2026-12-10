import 'dart:io';

import 'package:icerik/src/hedef.dart';
import 'package:icerik/src/kok.dart';

/// `scripts/db_kur.sh` ile temiz bir yerel test veritabanı kurar.
Future<YerelHedef> testDb(String ad, {bool seed = true}) async {
  final kok = repoKoku();
  final r = await Process.run(
    'bash',
    ['$kok/scripts/db_kur.sh'],
    environment: {'TEST_DB': ad, 'SEED': seed ? '1' : '0'},
  );
  if (r.exitCode != 0) throw StateError('db_kur.sh başarısız: ${r.stderr}');
  return YerelHedef(db: ad);
}
