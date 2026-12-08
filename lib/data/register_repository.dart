import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/register.dart';

/// Reads and writes the whole register to the device's own storage, as one
/// JSON document under one key. No server, no sync, no socket.
class RegisterRepository {
  RegisterRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a device that would not hand over storage: the app still adds up,
  /// it just cannot keep anything, and says so.
  RegisterRepository.unavailable() : _prefs = null;

  static const String storageKey = 'handloom_wage_register.v1';

  /// Where an unreadable document is moved aside, so the next save cannot
  /// overwrite the only copy of someone's wage history.
  static const String quarantineKey = 'handloom_wage_register.unreadable';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  Future<Register> load() async {
    final prefs = _prefs;
    final raw = prefs?.getString(storageKey);
    if (prefs == null || raw == null || raw.isEmpty) return Register.empty;
    try {
      return Register.fromJson(jsonDecode(raw));
    } on FormatException {
      await prefs.setString(quarantineKey, raw);
      return Register.empty;
    }
  }

  /// False if the platform refused to store it.
  Future<bool> save(Register register) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(register.toJson()));
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
