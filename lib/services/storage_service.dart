import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/router_models.dart';

class StorageService {
  static const _routersKey = 'saved_routers_v2';
  static const _nicknamesKey = 'device_nicknames_v2';
  static const _blockedKey = 'blocked_devices_v2';
  static const _tradersModeKey = 'traders_mode_v2';

  static Future<List<SavedRouter>> loadRouters() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_routersKey);
    if (raw == null || raw.isEmpty) {
      return [
        SavedRouter(
          id: 'default_1',
          name: 'الراوتر الرئيسي',
          ip: '192.168.1.1',
          brand: 'WE / ZTE',
          adminUser: 'admin',
          adminPass: '',
          wifiSsid: '',
          wifiPass: '',
          notes: 'كلمة السر الافتراضية مطبوعة في ظهر الراوتر',
        ),
      ];
    }
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => SavedRouter.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveRouters(List<SavedRouter> routers) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_routersKey, jsonEncode(routers.map((r) => r.toJson()).toList()));
  }

  static Future<Map<String, String>> loadNicknames() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_nicknamesKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw) as Map;
      return m.map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveNicknames(Map<String, String> map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nicknamesKey, jsonEncode(map));
  }

  static Future<List<BlockedEntry>> loadBlocked() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_blockedKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => BlockedEntry.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveBlocked(List<BlockedEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_blockedKey, jsonEncode(entries.map((e) => e.toJson()).toList()));
  }

  static Future<bool> loadTradersMode({required bool defaultValue}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_tradersModeKey) ?? defaultValue;
  }

  static Future<void> saveTradersMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_tradersModeKey, enabled);
  }
}
