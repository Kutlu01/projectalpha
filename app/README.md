# ProjectAlpha — Flutter uygulaması

Kurulum için: `../docs/KURULUM.md`. Tasarım ve plan: `../docs/superpowers/`.

## Test

```bash
flutter test
```

Test verisi (`test/fixtures/*.json`) veritabanından üretilir: depo kökünde `bash scripts/test_db.sh && bash scripts/export_fixtures.sh`.

## Çalıştırma / derleme

İçerik sunucusu ayarları `--dart-define` ile verilir. Publishable anahtar istemciye açık bir anahtardır,
ama `service_role` / `sb_secret_` anahtarları **asla** buraya konmaz.

```bash
flutter run --dart-define=SUPABASE_URL=https://piagwjkicetmveipjvhx.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Google Play için (önce `android/key.properties.example` dosyasına bakın):

```bash
flutter build appbundle --release --dart-define=SUPABASE_URL=https://piagwjkicetmveipjvhx.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Bu ayarlar olmadan derlenen release sürümü açılışta "hatalı derlenmiş" uyarısı gösterir.
