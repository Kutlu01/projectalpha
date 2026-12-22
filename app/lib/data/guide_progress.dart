import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'guide_steps_v1';
const _omur = Duration(days: 7);

typedef StepMarks = ({DateTime at, Set<int> steps});

/// Rehberlerde tamamlandı olarak işaretlenen adımlar, araç ve rehber başına. İşin yarım kalıp devam
/// etmesi içindir: bir hafta dokunulmayan işaretler silinir, sonraki bakım boş listeyle başlar.
class GuideProgress extends AsyncNotifier<Map<String, StepMarks>> {
  static String keyFor(String vehicleId, String guideSlug) => '$vehicleId/$guideSlug';

  @override
  Future<Map<String, StepMarks>> build() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return const {};
    try {
      final sinir = DateTime.now().subtract(_omur);
      final out = <String, StepMarks>{};
      (jsonDecode(raw) as Map<String, dynamic>).forEach((k, v) {
        final at = DateTime.parse((v as Map<String, dynamic>)['at'] as String);
        if (at.isAfter(sinir)) out[k] = (at: at, steps: (v['steps'] as List<dynamic>).cast<int>().toSet());
      });
      return out;
    } on Object catch (e) {
      debugPrint('Adım işaretleri okunamadı: $e');
      return const {};
    }
  }

  Future<void> toggle(String key, int step) async {
    final now = (await future)[key]?.steps ?? const <int>{};
    await _write(key, now.contains(step) ? now.difference({step}) : {...now, step});
  }

  Future<void> reset(String key) async {
    await future;
    await _write(key, const {});
  }

  Future<void> _write(String key, Set<int> steps) async {
    final next = {...state.requireValue};
    steps.isEmpty ? next.remove(key) : next[key] = (at: DateTime.now(), steps: steps);
    state = AsyncData(next);
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _key,
      jsonEncode({
        for (final MapEntry(key: k, value: v) in next.entries)
          k: {'at': v.at.toIso8601String(), 'steps': v.steps.toList()},
      }),
    );
  }
}

final guideProgressProvider = AsyncNotifierProvider<GuideProgress, Map<String, StepMarks>>(GuideProgress.new);
