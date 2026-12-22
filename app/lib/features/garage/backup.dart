import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/garage.dart';
import '../../data/garage_backup.dart';
import '../../data/providers.dart';
import '../common/save_error.dart';

/// Yedek dosyasını kaydetme ve seçme. Testlerde sahtesi kullanılır.
abstract class BackupFiles {
  /// Kullanıcı vazgeçerse `false`.
  Future<bool> save(String name, Uint8List bytes);

  /// Seçilen dosyanın metni; kullanıcı vazgeçerse `null`.
  Future<String?> open();
}

/// Android'in kendi dosya penceresiyle kaydeder ve seçer; depolama izni gerekmez.
class DeviceBackupFiles implements BackupFiles {
  const DeviceBackupFiles();

  static const _enBuyuk = 5 * 1024 * 1024;

  @override
  Future<bool> save(String name, Uint8List bytes) async =>
      await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: 'application/json') != null;

  @override
  Future<String?> open() async {
    final f = await FilePicker.pickFile();
    if (f == null) return null;
    if ((await f.length() ?? 0) > _enBuyuk) throw const FormatException('dosya çok büyük');
    return utf8.decode(await f.readAsBytes());
  }
}

final backupFilesProvider = Provider<BackupFiles>((ref) => const DeviceBackupFiles());

void _bildir(BuildContext context, String metin) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(metin)));

Future<void> saveBackup(BuildContext context, WidgetRef ref) async {
  final garage = ref.read(garageProvider).value;
  if (garage == null || garage.vehicles.isEmpty) return;
  final gun = DateTime.now().toIso8601String().substring(0, 10);
  try {
    final ok = await ref
        .read(backupFilesProvider)
        .save('projectalpha-garaj-$gun.json', utf8.encode(encodeGarageBackup(garage)));
    if (ok && context.mounted) _bildir(context, 'Yedek kaydedildi. Dosyada plaka ve km bilginiz bulunur.');
  } on Object catch (e) {
    debugPrint('Yedek kaydedilemedi: $e');
    if (context.mounted) showSaveError(context);
  }
}

/// Yedek dosyasını seçtirip garaja ekler. Geri yüklendiyse `true`.
Future<bool> restoreBackup(BuildContext context, WidgetRef ref) async {
  final GarageState yedek;
  try {
    final metin = await ref.read(backupFilesProvider).open();
    if (metin == null) return false;
    yedek = decodeGarageBackup(metin);
  } on Object catch (e) {
    debugPrint('Yedek okunamadı: $e');
    if (context.mounted) _bildir(context, 'Bu dosya geçerli bir garaj yedeği değil.');
    return false;
  }
  if (!context.mounted) return false;
  final adet = yedek.vehicles.length;
  if (ref.read(garageProvider).value?.vehicles.isNotEmpty ?? false) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Yedek geri yüklensin mi?'),
        content: Text(
          'Yedekte $adet araç var. Garajınızda aynı araç varsa bilgileri yedekteki haline döner; diğer araçlarınız kalır.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Geri yükle')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return false;
  }
  try {
    await ref.read(garageProvider.notifier).restore(yedek);
  } on Object {
    if (context.mounted) showSaveError(context);
    return false;
  }
  if (context.mounted) _bildir(context, '$adet araç geri yüklendi.');
  return true;
}
