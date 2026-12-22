import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/core/tr_text.dart';

void main() {
  test('arama Türkçe harf, büyük-küçük ve boşluk farkını görmez', () {
    for (final (metin, aranan) in [
      ('Škoda', 'skoda'),
      ('Citroën', 'citroen'),
      ('Işık yandı', 'ISIK'),
      ('Şarj sistemi', 'sarj'),
      ('C Serisi', 'cserisi'),
      ('Motor yağı değişimi', 'değiş yağ'),
      ('INFINITI', 'infiniti'),
    ]) {
      expect(matchesTr(metin, aranan), isTrue, reason: '$metin / $aranan');
    }
    expect(matchesTr('Corolla', 'corsa'), isFalse);
    expect(matchesTr('Corolla', '  '), isTrue);
  });

  test('sıralama alfabetik ve sayılar büyüklüğüne göredir', () {
    final l = ['Megane', 'Clio', '3008', '208', '2008', 'Çelik', 'i20', 'i10', 'Austral']..sort(compareTr);
    expect(l, ['208', '2008', '3008', 'Austral', 'Çelik', 'Clio', 'i10', 'i20', 'Megane']);
  });
}
