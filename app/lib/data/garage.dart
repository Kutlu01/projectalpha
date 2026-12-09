import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/km.dart';
import '../core/models/json_read.dart';

/// Kullanıcının garajındaki bir araç. Yalnızca cihazda saklanır; sunucuya gönderilmez.
class VehicleProfile {
  const VehicleProfile({
    required this.id,
    required this.engineSlug,
    required this.brand,
    required this.model,
    required this.generation,
    required this.year,
    required this.engineName,
    required this.bodyType,
    required this.km,
    required this.kmUpdatedAt,
    this.plate,
  });

  factory VehicleProfile.fromJson(Map<String, dynamic> j) {
    final updated = DateTime.tryParse(req<String>(j, 'km_updated_at'));
    if (updated == null) throw const FormatException('"km_updated_at" tarih değil');
    return VehicleProfile(
      id: req(j, 'id'),
      engineSlug: req(j, 'engine_slug'),
      brand: req(j, 'brand'),
      model: req(j, 'model'),
      generation: req(j, 'generation'),
      year: req(j, 'year'),
      engineName: req(j, 'engine_name'),
      bodyType: req(j, 'body_type'),
      km: req(j, 'km'),
      kmUpdatedAt: updated,
      plate: opt(j, 'plate'),
    );
  }

  final String id;
  final String engineSlug;
  final String brand;
  final String model;
  final String generation;
  final int year;
  final String engineName;
  final String bodyType;
  final int km;
  final DateTime kmUpdatedAt;
  final String? plate;

  String get title => '$brand $generation · $engineName';
  String get subtitle => '$year · ${formatKm(km)}';

  Map<String, dynamic> toJson() => {
    'id': id,
    'engine_slug': engineSlug,
    'brand': brand,
    'model': model,
    'generation': generation,
    'year': year,
    'engine_name': engineName,
    'body_type': bodyType,
    'km': km,
    'km_updated_at': kmUpdatedAt.toIso8601String(),
    'plate': plate,
  };

  VehicleProfile copyWith({int? km, DateTime? kmUpdatedAt}) => VehicleProfile(
    id: id,
    engineSlug: engineSlug,
    brand: brand,
    model: model,
    generation: generation,
    year: year,
    engineName: engineName,
    bodyType: bodyType,
    km: km ?? this.km,
    kmUpdatedAt: kmUpdatedAt ?? this.kmUpdatedAt,
    plate: plate,
  );
}

class GarageState {
  const GarageState({this.vehicles = const [], this.activeId});

  final List<VehicleProfile> vehicles;
  final String? activeId;

  /// [activeId] ile eşleşen araç; eşleşme yoksa ilk araç; garaj boşsa `null`.
  VehicleProfile? get active {
    for (final v in vehicles) {
      if (v.id == activeId) return v;
    }
    return vehicles.isEmpty ? null : vehicles.first;
  }
}

class GarageStore {
  static const _listKey = 'garage_v1';
  static const _activeKey = 'garage_active_v1';

  Future<GarageState> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_listKey);
    if (raw == null) return const GarageState();
    try {
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => VehicleProfile.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
      return GarageState(vehicles: list, activeId: p.getString(_activeKey));
    } on Object {
      // Bozuk kayıt: boş garajla açılır, kullanıcı aracını yeniden ekler.
      return const GarageState();
    }
  }

  Future<void> save(GarageState s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_listKey, jsonEncode([for (final v in s.vehicles) v.toJson()]));
    final active = s.active?.id;
    active == null ? await p.remove(_activeKey) : await p.setString(_activeKey, active);
  }
}
