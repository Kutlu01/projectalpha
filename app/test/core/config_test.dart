import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/core/config.dart';

void main() {
  test('release derlemesinde backend ayarı yoksa hata mesajı verir', () {
    expect(AppConfig.configProblem(isRelease: true, hasBackend: false), isNotNull);
  });

  test('backend ayarı varsa ya da geliştirme derlemesiyse sorun yok', () {
    expect(AppConfig.configProblem(isRelease: true, hasBackend: true), isNull);
    expect(AppConfig.configProblem(isRelease: false, hasBackend: false), isNull);
  });
}
