# Bakım ve muayene hatırlatıcı + reklam yeri — tasarım

## Amaç

Kullanıcı aracının bakımını ve muayenesini unutmasın. Bildirim telefona gelir, dokununca uygulama ne yapılacağını ve
araca uygun yağ/filtre bilgisini gösterir. Ayrıca ana sayfa reklamsız olur; reklam yalnızca Tamir ve Bakım sayfalarında
görünür.

## Kararlar

**Proje sahibinin kararları:**
- Ana sayfada reklam yok; reklam yalnızca Tamir/Bakım bölüm sayfalarında.
- Bakım bildirimi km ya da yıl sınırına göre; bakımdan **1 ay** ve **1 hafta** önce.
- Ana sayfada Tamir ve Bakım'ın altında **"Hatırlatıcılar"** düğmesi bulunur ve aynı sayfayı açar.
- Bildirime dokununca "Hatırlatıcılar" sayfası açılır: yapılacak bakımın içeriği, araca uygun yağ ve filtre özellikleri.
- Muayene hatırlatıcı yalnız tarih bazlı. Kullanıcıdan son muayene tarihi istenir. Sıfır araç ilk muayeneye tescilden
  **3 yıl** sonra, sonra **2 yılda bir** girer.
- Km'nin hangi güne denk geleceği yıllık km tahminiyle hesaplanır (yaklaşım A): araç eklerken "yılda yaklaşık kaç km"
  sorulur, varsayılan **15.000**. Kullanıcı km güncelledikçe tahmin gerçek kullanıma göre düzeltilir.

**Claude'un kararları (itiraz edilebilir):**
- Bildirimler sunucusuz, telefonda zamanlanır (`flutter_local_notifications`). Plaka, km ve tarihler telefondan çıkmaz.
- Bildirim saati yerel 10:00. Uygulama her açıldığında ve bilgiler değiştiğinde bütün bildirimler yeniden kurulur;
  telefon yeniden başlayınca da korunur.
- Araç başına girilen bilgiler: son bakım tarihi ve km'si, yıllık km, son muayene tarihi ya da (hiç muayene olmadıysa)
  ilk tescil tarihi. Bilmeyen kullanıcı boş bırakabilir; o hatırlatıcı kurulmaz ve sayfada "bilgi eksik" yazar.
  Garajda zaten olan araçlar için bu bilgiler Hatırlatıcılar sayfasından girilir.
- Bakım tarihi = şu iki tarihten önce geleni: son bakım + bakım aralığı (ay); km'nin son bakım km'si + aralık km'ye
  ulaşacağı tahmini gün. Yıllık km tahmini: girilen değer; iki km güncellemesi arasında yeterli süre (≥30 gün) varsa
  gerçek kullanım.
- Bildirim zamanı geçmişse o bildirim atlanır; tarih geçtiyse sayfada "bakım zamanı geldi" uyarısı çıkar.
- "Bakım yapıldı" ve "Muayene yapıldı" düğmeleri bugünün tarihini (ve güncel km'yi) son bakım/muayene olarak kaydeder.
- Bakım aralığı, yağ özelliği/viskozitesi/miktarı ve filtre bilgileri motor başına `araclar.yaml` `degerler` altına
  **kaynaklı** olarak eklenir; uygulamaya mevcut paket alanı (`specs`) ile gelir. Değer yoksa sayfa "kılavuzdaki değer"
  der; bakım aralığı yoksa varsayılan **12 ay / 15.000 km** kullanılır ve sayfada bunun varsayım olduğu yazar.
- Bakım içeriği: yağ ve yağ filtresi, hava filtresi, polen filtresi kontrolü/değişimi, sıvı ve lastik kontrolleri;
  araçta varsa ilgili rehberlere bağlantı.
- Android 13+ bildirim izni Hatırlatıcılar sayfasında ve ilk kurulumda istenir.

## Hedef olmayanlar

- Sunucudan bildirim (push) yok. Takvim entegrasyonu yok.
- Muayene için km kuralı yok (yalnız tarih). Ticari araç kuralları yok.
- Bakım geçmişi listesi yok; yalnızca son bakım tutulur.

## Kaçınılacaklar

- Kaynaksız yağ/filtre değeri göstermek.
- Yanlış zamanda (ör. geçmiş tarihe) toplu bildirim yağdırmak.
- Plaka, km ya da tarihlerin sunucuya gitmesi.

## Test

- Tarih/km hesapları ve muayene kuralı için birim testleri (sınır durumları: geçmiş tarih, eksik bilgi, sıfır araç).
- Bildirim zamanlayıcısı için sahte (fake) zamanlayıcıyla testler; Hatırlatıcılar sayfası ve reklam yeri için widget testleri.
- Release APK emülatörde açılış ve bildirime dokununca sayfanın açıldığı denenir.
