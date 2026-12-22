import 'package:projectalpha/features/reminders/reminder_scheduler.dart';

import 'dart:async';
import 'dart:convert';

import 'package:projectalpha/data/content_api.dart';
import 'package:projectalpha/data/content_store.dart';
import 'package:projectalpha/features/ads/ads_service.dart';
import 'package:projectalpha/features/garage/backup.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:io';
import 'dart:typed_data';

/// test/fixtures altındaki JSON dosyasını okur (scripts/export_fixtures.sh üretir).
Map<String, dynamic> readFixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map<String, dynamic>;

/// Bellek içi ContentApi: çevrimdışı durumu ve indirme sayılarını test eder.
class FakeContentApi implements ContentApi {
  FakeContentApi({
    this.release = 1,
    this.offline = false,
    Map<String, Map<String, dynamic>>? bundles,
    this.catalog,
  }) : bundles = bundles ?? {};

  int release;
  bool offline;
  Map<String, Map<String, dynamic>> bundles;
  Map<String, dynamic>? catalog;
  int bundleCalls = 0;
  int catalogCalls = 0;

  /// true ise sürüm sorgusu hiç yanıt vermez (asılı kalan bağlantı).
  bool hang = false;

  /// true ise internet vardır ama sunucu hata döndürür (bakım, kota, 5xx).
  bool serverDown = false;

  void _check() {
    if (serverDown) throw StateError('500 (test)');
    if (offline) throw const SocketException('çevrimdışı (test)');
  }

  @override
  Future<int> fetchRelease() async {
    _check();
    if (hang) return Completer<int>().future;
    return release;
  }

  @override
  Future<Map<String, dynamic>> fetchCatalog() async {
    _check();
    catalogCalls++;
    return {...?catalog, 'release': release};
  }

  @override
  Future<Map<String, dynamic>?> fetchBundle(String engineSlug) async {
    _check();
    bundleCalls++;
    final b = bundles[engineSlug];
    return b == null ? null : {...b, 'release': release};
  }
}

/// Dosya sistemi kullanmayan önbellek (widget testlerinde gerçek dosya G/Ç'si sahte zamanlayıcıyla çalışmaz).
class MemoryContentStore extends ContentStore {
  MemoryContentStore() : super(Directory('/bellek'));

  final Map<String, Map<String, dynamic>> data = {};

  @override
  Future<Map<String, dynamic>?> read(String key) async => data[key];

  @override
  Future<void> write(String key, Map<String, dynamic> json) async => data[key] = json;
}

/// Platform kanalı kullanmayan reklam servisi.
class FakeAdsService extends AdsService {
  FakeAdsService({bool canShowAds = false, this.privacyOptionsRequired = false}) : _can = canShowAds;

  bool _can;
  int privacyOptionsShown = 0;

  @override
  final bool privacyOptionsRequired;

  @override
  bool get canShowAds => _can;

  set canShowAds(bool v) {
    _can = v;
    notifyListeners();
  }

  @override
  Future<void> init() async {}

  @override
  Future<void> showPrivacyOptions() async => privacyOptionsShown++;

  @override
  Widget buildBanner() => const SizedBox(height: 50, child: Text('test-banner'));
}

class ScheduledReminder {
  ScheduledReminder(this.id, this.at, this.title, this.body, this.payload);
  final int id;
  final DateTime at;
  final String title;
  final String body;
  final String payload;
}

class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.permission = true, this.initGate});

  bool permission;

  /// Verilirse bildirim sistemi bu tamamlanana kadar hazır olmaz; önce çağrılan işlemler hata verir.
  final Completer<void>? initGate;
  bool ready = false;
  int cancelAllCount = 0;
  int permissionRequests = 0;
  final scheduled = <ScheduledReminder>[];
  void Function(String payload)? onTap;

  @override
  Future<void> init(void Function(String payload) onTap) async {
    this.onTap = onTap;
    await initGate?.future;
    ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<void> cancelAll() async {
    if (!ready && initGate != null) throw StateError('bildirim sistemi hazır değil');
    cancelAllCount++;
    scheduled.clear();
  }

  @override
  Future<void> schedule(int id, DateTime at, String title, String body, String payload) async =>
      scheduled.add(ScheduledReminder(id, at, title, body, payload));
}

/// Dosya seçici açmayan yedekleme: kaydedileni bellekte tutar, [toOpen] içeriğini seçilmiş dosya gibi verir.
class FakeBackupFiles implements BackupFiles {
  FakeBackupFiles({this.toOpen, this.cancel = false});

  String? toOpen;
  bool cancel;
  String? savedName;
  String? saved;

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    if (cancel) return false;
    savedName = name;
    saved = utf8.decode(bytes);
    return true;
  }

  @override
  Future<String?> open() async => cancel ? null : toOpen;
}
