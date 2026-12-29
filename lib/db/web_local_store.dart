import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

typedef JsonMap = Map<String, dynamic>;

class WebLocalStore {
  static SharedPreferences? _prefs;

  static Future<SharedPreferences> _getPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  static Future<JsonMap?> loadJsonMap(String key) async {
    try {
      final prefs = await _getPrefs();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> saveJsonMap(String key, JsonMap data) async {
    try {
      final prefs = await _getPrefs();
      return await prefs.setString(key, jsonEncode(data));
    } catch (_) {
      return false;
    }
  }
}