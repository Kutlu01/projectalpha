import 'dart:convert';
import 'dart:io';

/// test/fixtures altındaki JSON dosyasını okur (scripts/export_fixtures.sh üretir).
Map<String, dynamic> readFixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map<String, dynamic>;
