# projectalpha — Geliştirme Ortamı Kurulumu

Projenin tek ana kopyası GitHub'daki **Kutlu01/projectalpha** (private) reposudur.
Hangi bilgisayardan çalışırsanız çalışın, işe başlarken son hali çekin (`git pull`), bitirince gönderin (`git push`).

## 1. Bulutta (önerilen, kurulum gerektirmez)

1. https://claude.ai/code adresini açın.
2. Yeni oturumda repo olarak **Kutlu01/projectalpha**, ortam olarak **projectalpha** seçin.
3. Ortamın kurulum betiği Flutter ve Android SDK'yı kendisi kurar (ilk açılış birkaç dakika sürebilir).

Bu yöntem her bilgisayarda ve telefonda aynı şekilde çalışır.

## 2. Ev bilgisayarında yerel kurulum (Windows)

Aşağıdaki sürümler bulut ortamıyla aynıdır: Flutter stable (3.50.x), Android SDK 36, build-tools 36.0.0,
NDK 28.2.13676358, Java 17 veya 21.

1. **Git:** https://git-scm.com/download/win
2. **Android Studio:** https://developer.android.com/studio
   - İlk açılışta SDK'yı kurun.
   - SDK Manager'dan *Android SDK Platform 36*, *Build-Tools 36*, *NDK (Side by side)*,
     *Command-line Tools* ve *Platform-Tools* seçin.
   - Eklentiler bölümünden **Flutter** eklentisini kurun.
3. **Flutter SDK:** https://docs.flutter.dev/get-started/install/windows/mobile
   - Zip'i `C:\dev\flutter` klasörüne açın ve `C:\dev\flutter\bin` klasörünü PATH'e ekleyin.
4. Lisansları kabul edip kontrol edin:
   ```bash
   flutter doctor --android-licenses
   ```
   ```bash
   flutter doctor
   ```
5. **Node.js LTS** (Supabase CLI için): https://nodejs.org. Ardından `npx supabase --version` ile kontrol edin.
6. **Claude Code:** https://code.claude.com/docs adresindeki kurulum adımlarını izleyin, ardından proje klasöründe `claude` çalıştırın.
7. Repoyu indirin:
   ```bash
   git clone https://github.com/Kutlu01/projectalpha.git
   ```

macOS'ta Flutter kurulumu aynıdır; ayrıca `xcode-select --install` gerekir (yalnızca iOS aşamasında).

## 3. Telefonda test

Android telefonda *Geliştirici seçenekleri > USB hata ayıklama* açın. Telefonu USB ile bağlayıp `flutter run` çalıştırın.
Bulutta derlenen APK'yı da telefona indirip kurabilirsiniz.
