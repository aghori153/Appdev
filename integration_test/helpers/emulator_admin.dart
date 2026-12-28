import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Test setup that skips the security rules: the Firestore emulator lets a
/// request through when it says "Bearer owner". The live database does
/// not, so this only works in tests against the emulator.
///
/// Used to put data in place that the app itself could never write (a
/// published car before any inspector exists, a changed price).
abstract final class EmulatorAdmin {
  static String get _host =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : 'localhost';

  static Uri _doc(String path, [Map<String, dynamic>? query]) => Uri.http(
    '$_host:8080',
    '/v1/projects/${Firebase.app().options.projectId}/databases/(default)'
        '/documents/$path',
    query,
  );

  /// Writes the whole document at [path].
  static Future<void> set(String path, Map<String, dynamic> data) =>
      _patch(_doc(path), data);

  /// Changes only the fields in [data].
  static Future<void> update(String path, Map<String, dynamic> data) =>
      _patch(_doc(path, {'updateMask.fieldPaths': data.keys.toList()}), data);

  static Future<void> _patch(Uri uri, Map<String, dynamic> data) async {
    final response = await http.patch(
      uri,
      headers: {
        'Authorization': 'Bearer owner',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'fields': _fields(data)}),
    );
    if (response.statusCode != 200) {
      throw StateError(
        'Emulator write failed (${response.statusCode}): ${response.body}',
      );
    }
  }

  static Map<String, dynamic> _fields(Map<String, dynamic> map) => {
    for (final e in map.entries) e.key: _value(e.value),
  };

  /// Firestore's REST format: every value says what type it is.
  static Map<String, dynamic> _value(Object? v) => switch (v) {
    null => {'nullValue': null},
    final bool b => {'booleanValue': b},
    final int i => {'integerValue': '$i'},
    final double d => {'doubleValue': d},
    final String s => {'stringValue': s},
    final Timestamp t => {
      'timestampValue': t.toDate().toUtc().toIso8601String(),
    },
    final DateTime d => {'timestampValue': d.toUtc().toIso8601String()},
    final List<Object?> l => {
      'arrayValue': {
        'values': [for (final e in l) _value(e)],
      },
    },
    final Map<String, dynamic> m => {
      'mapValue': {'fields': _fields(m)},
    },
    _ => throw ArgumentError('Unsupported value: $v'),
  };
}
