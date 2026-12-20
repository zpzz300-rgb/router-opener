import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/router_models.dart';

class StorageService {
  static const _routersKey = 'saved_routers_v2';
  static const _nicknamesKey = 'device_nicknames_v2';
  static const _blockedKey = 'blocked_devices_v2';
  static const _tradersModeKey = 'traders_mode_v2';
  static const _lastSnapshotKey = 'last_router_snapshot_v1';
  static const _knownMacsKey = 'known_macs_v1';
  static const _ssidProfilesKey = 'ssid_profiles_v1';
  static const _whitelistKey = 'whitelist_entries_v1';
  static const _whitelistEnabledKey = 'whitelist_enabled_v1';
  static const _lockNetworkKey = 'lock_network_v1';
  static const _deviceSpeedLimitsKey = 'device_speed_limits_v1';
  static const _mikrotikConfigKey = 'mikrotik_config_v1';
  static const _mikrotikVouchersKey = 'mikrotik_vouchers_v1';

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

  static Future<RouterLiveSnapshot?> loadLastSnapshot() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastSnapshotKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return RouterLiveSnapshot.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveLastSnapshot(RouterLiveSnapshot snap) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSnapshotKey, jsonEncode(snap.toJson()));
  }

  static Future<Set<String>> loadKnownMacs() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_knownMacsKey);
    if (list == null) return {};
    return list.map((e) => e.toUpperCase()).toSet();
  }

  static Future<void> saveKnownMacs(Set<String> macs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_knownMacsKey, macs.map((e) => e.toUpperCase()).toList());
  }

  static List<WifiSsidProfile> defaultSsidProfiles() => const [
        WifiSsidProfile(
          id: 'SSID1',
          label: 'الشبكة الرئيسية 2.4GHz',
          band: '2.4GHz',
          name: 'WE_E03B4C',
          enabled: true,
          hidden: false,
          speedLimitMbps: 0,
          maxClients: 16,
        ),
        WifiSsidProfile(
          id: 'SSID2',
          label: 'شبكة الضيوف / الأولاد 2.4GHz',
          band: '2.4GHz',
          name: 'Guest_2.4G',
          enabled: false,
          hidden: false,
          clientIsolation: true,
          speedLimitMbps: 5,
          maxClients: 5,
        ),
        WifiSsidProfile(
          id: 'SSID5',
          label: 'الشبكة السريعة 5GHz',
          band: '5GHz',
          name: 'WE_E03B4C',
          enabled: true,
          hidden: false,
          speedLimitMbps: 0,
          maxClients: 16,
        ),
        WifiSsidProfile(
          id: 'SSID6',
          label: 'شبكة الضيوف / الشغل 5GHz',
          band: '5GHz',
          name: 'Guest_5G',
          enabled: false,
          hidden: false,
          clientIsolation: true,
          speedLimitMbps: 10,
          maxClients: 6,
        ),
      ];

  static Future<List<WifiSsidProfile>> loadSsidProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_ssidProfilesKey);
    if (raw == null || raw.isEmpty) return defaultSsidProfiles();
    try {
      final list = jsonDecode(raw) as List;
      if (list.isEmpty) return defaultSsidProfiles();
      return list.map((e) => WifiSsidProfile.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return defaultSsidProfiles();
    }
  }

  static Future<void> saveSsidProfiles(List<WifiSsidProfile> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ssidProfilesKey, jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  static Future<List<WhitelistEntry>> loadWhitelist() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_whitelistKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => WhitelistEntry.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveWhitelist(List<WhitelistEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_whitelistKey, jsonEncode(entries.map((e) => e.toJson()).toList()));
  }

  static Future<bool> loadWhitelistEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_whitelistEnabledKey) ?? false;
  }

  static Future<void> saveWhitelistEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_whitelistEnabledKey, value);
  }

  static Future<bool> loadLockNetwork() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_lockNetworkKey) ?? false;
  }

  static Future<void> saveLockNetwork(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lockNetworkKey, value);
  }

  static Future<Map<String, double>> loadDeviceSpeedLimits() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_deviceSpeedLimitsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw) as Map;
      return m.map((k, v) => MapEntry(k.toString().toUpperCase(), (v as num?)?.toDouble() ?? 0));
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveDeviceSpeedLimits(Map<String, double> map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deviceSpeedLimitsKey, jsonEncode(map));
  }

  static Future<MikrotikConfig> loadMikrotikConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_mikrotikConfigKey);
    if (raw == null || raw.isEmpty) return const MikrotikConfig();
    try {
      return MikrotikConfig.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return const MikrotikConfig();
    }
  }

  static Future<void> saveMikrotikConfig(MikrotikConfig cfg) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_mikrotikConfigKey, jsonEncode(cfg.toJson()));
  }

  static Future<List<MikrotikVoucher>> loadMikrotikVouchers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_mikrotikVouchersKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => MikrotikVoucher.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveMikrotikVouchers(List<MikrotikVoucher> vouchers) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_mikrotikVouchersKey, jsonEncode(vouchers.map((v) => v.toJson()).toList()));
  }
}
