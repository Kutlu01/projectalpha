import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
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
    this.yearlyKm,
    this.lastServiceDate,
    this.lastServiceKm,
    this.lastInspectionDate,
    this.registrationDate,
    this.commercial = false,
    this.serviceIntervalKm,
    this.serviceIntervalMonths,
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
      yearlyKm: opt(j, 'yearly_km'),
      lastServiceDate: _tarih(j, 'last_service_date'),
      lastServiceKm: opt(j, 'last_service_km'),
      lastInspectionDate: _tarih(j, 'last_inspection_date'),
      registrationDate: _tarih(j, 'registration_date'),
      commercial: opt<bool>(j, 'commercial') ?? false,
      serviceIntervalKm: opt(j, 'service_interval_km'),
      serviceIntervalMonths: opt(j, 'service_interval_months'),
    );
  }

  static DateTime? _tarih(Map<String, dynamic> j, String k) {
    final s = opt<String>(j, k);
    return s == null ? null : DateTime.tryParse(s);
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

  // Hatırlatıcı bilgileri (isteğe bağlı; yalnız cihazda).
  final int? yearlyKm;
  final DateTime? lastServiceDate;
  final int? lastServiceKm;
  final DateTime? lastInspectionDate;

  /// Hiç muayene olmamış araç için ilk tescil tarihi.
  final DateTime? registrationDate;

  /// Ticari araç ya da kamyonet: muayenesi her yıldır (hususi otomobilde 3, sonra 2 yıl).
  final bool commercial;

  /// Kullanıcının kılavuzdan girdiği bakım aralığı; girilmediyse içerikteki değer kullanılır.
  final int? serviceIntervalKm;
  final int? serviceIntervalMonths;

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
    'yearly_km': yearlyKm,
    'last_service_date': lastServiceDate?.toIso8601String(),
    'last_service_km': lastServiceKm,
    'last_inspection_date': lastInspectionDate?.toIso8601String(),
    'registration_date': registrationDate?.toIso8601String(),
    'commercial': commercial,
    'service_interval_km': serviceIntervalKm,
    'service_interval_months': serviceIntervalMonths,
  };

  VehicleProfile copyWith({
    int? km,
    DateTime? kmUpdatedAt,
    DateTime? lastServiceDate,
    int? lastServiceKm,
    DateTime? lastInspectionDate,
    bool? commercial,
  }) => _with(
    km: km ?? this.km,
    kmUpdatedAt: kmUpdatedAt ?? this.kmUpdatedAt,
    yearlyKm: yearlyKm,
    lastServiceDate: lastServiceDate ?? this.lastServiceDate,
    lastServiceKm: lastServiceKm ?? this.lastServiceKm,
    lastInspectionDate: lastInspectionDate ?? this.lastInspectionDate,
    registrationDate: registrationDate,
    commercial: commercial ?? this.commercial,
    serviceIntervalKm: serviceIntervalKm,
    serviceIntervalMonths: serviceIntervalMonths,
  );

  /// Hatırlatıcı formundaki bilgilerin hepsini verilen değerlerle değiştirir (verilmeyen alan silinir).
  VehicleProfile withReminder({
    int? yearlyKm,
    DateTime? lastServiceDate,
    int? lastServiceKm,
    DateTime? lastInspectionDate,
    DateTime? registrationDate,
    int? serviceIntervalKm,
    int? serviceIntervalMonths,
  }) => _with(
    km: km,
    kmUpdatedAt: kmUpdatedAt,
    yearlyKm: yearlyKm,
    lastServiceDate: lastServiceDate,
    lastServiceKm: lastServiceKm,
    lastInspectionDate: lastInspectionDate,
    registrationDate: registrationDate,
    commercial: commercial,
    serviceIntervalKm: serviceIntervalKm,
    serviceIntervalMonths: serviceIntervalMonths,
  );

  VehicleProfile _with({
    required int km,
    required DateTime kmUpdatedAt,
    required int? yearlyKm,
    required DateTime? lastServiceDate,
    required int? lastServiceKm,
    required DateTime? lastInspectionDate,
    required DateTime? registrationDate,
    required bool commercial,
    required int? serviceIntervalKm,
    required int? serviceIntervalMonths,
  }) => VehicleProfile(
    id: id,
    engineSlug: engineSlug,
    brand: brand,
    model: model,
    generation: generation,
    year: year,
    engineName: engineName,
    bodyType: bodyType,
    km: km,
    kmUpdatedAt: kmUpdatedAt,
    plate: plate,
    yearlyKm: yearlyKm,
    lastServiceDate: lastServiceDate,
    lastServiceKm: lastServiceKm,
    lastInspectionDate: lastInspectionDate,
    registrationDate: registrationDate,
    commercial: commercial,
    serviceIntervalKm: serviceIntervalKm,
    serviceIntervalMonths: serviceIntervalMonths,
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

/// Araç kayıtlarını okur; bozuk kayıt atlanır, diğer araçlar kalır.
List<VehicleProfile> parseVehicles(List<dynamic> json) {
  final out = <VehicleProfile>[];
  for (final e in json) {
    try {
      out.add(VehicleProfile.fromJson(e as Map<String, dynamic>));
    } on Object catch (hata) {
      debugPrint('Bozuk araç kaydı atlandı: $hata');
    }
  }
  return out;
}

class GarageStore {
  static const _listKey = 'garage_v1';
  static const _activeKey = 'garage_active_v1';

  Future<GarageState> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_listKey);
    if (raw == null) return const GarageState();
    try {
      return GarageState(
        vehicles: parseVehicles(jsonDecode(raw) as List<dynamic>),
        activeId: p.getString(_activeKey),
      );
    } on Object {
      // Kaydın tamamı okunamıyor: boş garajla açılır, kullanıcı aracını yeniden ekler.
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
