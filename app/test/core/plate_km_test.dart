import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/core/km.dart';
import 'package:projectalpha/core/plate.dart';

void main() {
  test('örnek plakalar', () {
    expect(normalizePlate('54 ASP 543'), '54 ASP 543');
    expect(normalizePlate('34 AG 4560'), '34 AG 4560');
    expect(normalizePlate('34ag4560'), '34 AG 4560');
    expect(normalizePlate('  06   a   1234 '), '06 A 1234');
    expect(normalizePlate('34 abc 12'), '34 ABC 12');
    // Türkçe klavye büyük harf kipinde i tuşu 'İ' yazar; plakada İ olmadığından I sayılır.
    expect(normalizePlate('34 Kİ 123'), '34 KI 123');
  });

  test('geçersiz plakalar', () {
    for (final p in [
      '',
      '   ',
      '00 A 1234',
      '82 A 1234',
      '34 Ç 1234',
      '34 ÖA 123',
      '06 A 123',
      '06 AB 12',
      '06 ABC 1234',
      '06 ABCD 12',
      '34 AG 45601',
      'ABC',
    ]) {
      expect(normalizePlate(p), isNull, reason: p);
    }
  });

  test('kilometre', () {
    expect(parseKm('123.456'), 123456);
    expect(parseKm('123 456'), 123456);
    expect(parseKm('123,456'), 123456);
    expect(parseKm('0'), 0);
    expect(parseKm('2000000'), 2000000);
    expect(parseKm(''), isNull);
    expect(parseKm('-5'), isNull);
    expect(parseKm('2000001'), isNull);
    expect(parseKm('abc'), isNull);
    expect(formatKm(123456), '123.456 km');
    expect(formatKm(0), '0 km');
    expect(formatKm(2000000), '2.000.000 km');
  });
}
