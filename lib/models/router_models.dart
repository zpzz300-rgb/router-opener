class SavedRouter {
  final String id;
  final String name;
  final String ip;
  final String brand;
  final String adminUser;
  final String adminPass;
  final String wifiSsid;
  final String wifiPass;
  final String clientName;
  final String lineUser;
  final String notes;
  final String updatedAt;

  SavedRouter({
    required this.id,
    required this.name,
    required this.ip,
    this.brand = 'WE / ZTE',
    this.adminUser = 'admin',
    this.adminPass = '',
    this.wifiSsid = '',
    this.wifiPass = '',
    this.clientName = '',
    this.lineUser = '',
    this.notes = '',
    this.updatedAt = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ip': ip,
        'brand': brand,
        'adminUser': adminUser,
        'adminPass': adminPass,
        'wifiSsid': wifiSsid,
        'wifiPass': wifiPass,
        'clientName': clientName,
        'lineUser': lineUser,
        'notes': notes,
        'updatedAt': updatedAt,
      };

  factory SavedRouter.fromJson(Map<String, dynamic> j) => SavedRouter(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? 'راوتر',
        ip: j['ip']?.toString() ?? '192.168.1.1',
        brand: j['brand']?.toString() ?? 'WE / ZTE',
        adminUser: j['adminUser']?.toString() ?? 'admin',
        adminPass: j['adminPass']?.toString() ?? '',
        wifiSsid: j['wifiSsid']?.toString() ?? '',
        wifiPass: j['wifiPass']?.toString() ?? '',
        clientName: j['clientName']?.toString() ?? '',
        lineUser: j['lineUser']?.toString() ?? '',
        notes: j['notes']?.toString() ?? '',
        updatedAt: j['updatedAt']?.toString() ?? '',
      );

  String toWifiQrPayload() {
    final s = wifiSsid.replaceAll(';', r'\;').replaceAll(':', r'\:');
    final p = wifiPass.replaceAll(';', r'\;').replaceAll(':', r'\:');
    final enc = wifiPass.isEmpty ? 'nopass' : 'WPA';
    return 'WIFI:T:$enc;S:$s;P:$p;;';
  }
}

class SpeedTestRecord {
  final String timeLabel;
  final bool connected;
  final double downloadMbps;
  final int pingMs;
  final int connectedDevices;

  SpeedTestRecord({
    required this.timeLabel,
    required this.connected,
    required this.downloadMbps,
    required this.pingMs,
    required this.connectedDevices,
  });
}

class NetworkDevice {
  final String ip;
  final String mac;
  final String hostname;
  final int latencyMs;
  final bool isGateway;
  final bool isSelf;
  final String customName;

  NetworkDevice({
    required this.ip,
    required this.mac,
    required this.hostname,
    required this.latencyMs,
    required this.isGateway,
    required this.isSelf,
    this.customName = '',
  });

  String get vendorHint {
    if (isGateway) return 'الراوتر الرئيسي';
    if (isSelf) return 'موبايلك الحالي';
    final m = mac.toUpperCase();
    if (m.isEmpty) return hostname.isNotEmpty ? hostname : 'جهاز متصل';
    const prefixes = {
      'F4:F5:D8': 'Google',
      'DC:A6:32': 'Raspberry Pi',
      'B8:27:EB': 'Raspberry Pi',
      '00:1A:79': 'TP-Link',
      '50:C7:BF': 'TP-Link',
      'C0:25:E9': 'TP-Link',
      'F8:1A:67': 'TP-Link',
      'D8:0D:17': 'TP-Link',
      'B0:BE:76': 'TP-Link',
      '28:6C:07': 'Xiaomi',
      '64:CC:2E': 'Xiaomi',
      '78:11:DC': 'Xiaomi',
      '00:9E:C8': 'Xiaomi',
      '50:64:2B': 'Xiaomi',
      '7C:1D:D9': 'Huawei',
      '00:E0:FC': 'Huawei',
      '24:69:A5': 'Huawei',
      '48:46:FB': 'Huawei',
      'D4:6A:A8': 'Huawei',
      '3C:5A:B4': 'Google',
      'A4:83:E7': 'Apple',
      'F0:18:98': 'Apple',
      'BC:92:6B': 'Apple',
      '3C:22:FB': 'Apple',
      '28:CF:E9': 'Apple',
      'AC:BC:32': 'Apple',
      '34:23:BA': 'Samsung',
      'CC:07:AB': 'Samsung',
      '8C:77:12': 'Samsung',
      'A0:D0:5B': 'Samsung',
      '00:16:6C': 'Samsung',
      '14:49:E0': 'Samsung',
      '5C:F6:DC': 'Samsung',
      'D0:22:BE': 'Samsung',
      'E4:12:1D': 'Samsung',
      '00:1E:58': 'D-Link',
      'C8:3A:35': 'Tenda',
      'E8:9F:80': 'ZTE',
      'B0:AC:D2': 'ZTE / WE',
      '28:77:77': 'ZTE / WE',
      '54:22:F8': 'ZTE / WE',
      'CC:5E:F8': 'TP-Link / Realtek',
      '00:E0:4C': 'Realtek PC',
      '00:1B:21': 'Intel PC',
      '34:13:E8': 'Intel Wi-Fi',
      'AC:7B:A1': 'Intel Wi-Fi',
      '6C:40:08': 'Apple Mac',
      '18:FE:34': 'ESP Smart Device',
      '24:0A:C4': 'ESP Smart Device',
      '48:D6:D5': 'Google Home',
      '00:0C:42': 'MikroTik',
      '4C:5E:0C': 'MikroTik',
      '64:D1:54': 'MikroTik',
      'B8:69:F4': 'MikroTik',
      'CC:2D:E0': 'MikroTik',
      'D4:CA:6D': 'MikroTik',
      'E4:8D:8C': 'MikroTik',
      '00:17:88': 'Philips Hue',
      '10:08:B1': 'LG Smart TV',
      'A8:23:FE': 'LG Smart TV',
      '64:BC:0C': 'LG Phone',
      '00:1D:0F': 'TP-Link',
      'FC:EC:DA': 'Ubiquiti',
      '78:8A:20': 'Ubiquiti',
      '80:2A:A8': 'Ubiquiti',
      'A4:50:46': 'Xiaomi',
      '98:FA:9B': 'Lenovo',
      '3C:77:E6': 'HP PC',
      'D4:BE:D9': 'Dell PC',
      '1C:AF:F7': 'D-Link',
      '00:26:5A': 'D-Link',
      '2C:54:91': 'Oppo / Realme',
      '94:65:2D': 'OnePlus',
      '28:39:26': 'Vivo',
      '04:52:F3': 'Bose',
      '00:04:4B': 'Nvidia Shield',
    };
    if (m.length >= 8) {
      final p = m.substring(0, 8);
      if (prefixes.containsKey(p)) return prefixes[p]!;
    }
    if (hostname.isNotEmpty) return hostname;
    if (RouterClientInfo.isMacLocallyAdministered(m)) {
      return 'موبايل/تابلت (MAC خاص)';
    }
    return 'جهاز متصل';
  }
}

class BlockedEntry {
  final String mac;
  final String ip;
  final String label;
  final String blockedAt;

  BlockedEntry({
    required this.mac,
    required this.ip,
    required this.label,
    required this.blockedAt,
  });

  Map<String, dynamic> toJson() => {
        'mac': mac,
        'ip': ip,
        'label': label,
        'blockedAt': blockedAt,
      };

  factory BlockedEntry.fromJson(Map<String, dynamic> j) => BlockedEntry(
        mac: j['mac']?.toString() ?? '',
        ip: j['ip']?.toString() ?? '',
        label: j['label']?.toString() ?? '',
        blockedAt: j['blockedAt']?.toString() ?? '',
      );
}

class RouterClientInfo {
  final String name;
  final String mac;
  final String ipv4;
  final String ipv6;
  final String band; // '2.4GHz' | '5GHz' | 'LAN' | 'Wi-Fi'
  final String ssid;

  const RouterClientInfo({
    required this.name,
    required this.mac,
    required this.ipv4,
    this.ipv6 = '',
    this.band = 'Wi-Fi',
    this.ssid = '',
  });

  /// Returns true when the MAC address uses the locally-administered bit
  /// (common on Android/iOS randomized private Wi-Fi addresses).
  bool get isRandomizedMac => isMacLocallyAdministered(mac);

  static bool isMacLocallyAdministered(String mac) {
    final clean = mac.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (clean.length < 2) return false;
    final firstByte = int.tryParse(clean.substring(0, 2), radix: 16);
    if (firstByte == null) return false;
    return (firstByte & 0x02) != 0;
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'mac': mac,
        'ipv4': ipv4,
        'ipv6': ipv6,
        'band': band,
        'ssid': ssid,
      };

  factory RouterClientInfo.fromJson(Map<String, dynamic> j) => RouterClientInfo(
        name: j['name']?.toString() ?? 'جهاز متصل',
        mac: j['mac']?.toString().toUpperCase() ?? '',
        ipv4: j['ipv4']?.toString() ?? '',
        ipv6: j['ipv6']?.toString() ?? '',
        band: j['band']?.toString() ?? 'Wi-Fi',
        ssid: j['ssid']?.toString() ?? '',
      );
}

class RouterLiveSnapshot {
  final String routerIp;
  final String model;
  final String softwareVersion;
  final String linkStatus;
  final String modulation;
  final int actualDownKbps;
  final int actualUpKbps;
  final int attainableDownKbps;
  final int attainableUpKbps;
  final double snrDownDb;
  final double snrUpDb;
  final double attenuationDownDb;
  final double attenuationUpDb;
  final int crcDown;
  final int crcUp;
  final int fecDown;
  final int fecUp;
  final String uptime;
  final bool wifi24On;
  final String wifi24Channel;
  final String wifi24Ssid;
  final String wifi24Enc;
  final bool wifi5On;
  final String wifi5Channel;
  final String wifi5Ssid;
  final String wifi5Enc;
  final bool firewallOn;
  final String firewallLevel;
  final bool antiHackingOn;
  final bool wpsEnabled;
  final List<RouterClientInfo> clients;
  final String capturedAt;

  const RouterLiveSnapshot({
    this.routerIp = '192.168.1.1',
    this.model = '',
    this.softwareVersion = '',
    this.linkStatus = '',
    this.modulation = '',
    this.actualDownKbps = 0,
    this.actualUpKbps = 0,
    this.attainableDownKbps = 0,
    this.attainableUpKbps = 0,
    this.snrDownDb = 0,
    this.snrUpDb = 0,
    this.attenuationDownDb = 0,
    this.attenuationUpDb = 0,
    this.crcDown = 0,
    this.crcUp = 0,
    this.fecDown = 0,
    this.fecUp = 0,
    this.uptime = '',
    this.wifi24On = false,
    this.wifi24Channel = '',
    this.wifi24Ssid = '',
    this.wifi24Enc = '',
    this.wifi5On = false,
    this.wifi5Channel = '',
    this.wifi5Ssid = '',
    this.wifi5Enc = '',
    this.firewallOn = false,
    this.firewallLevel = '',
    this.antiHackingOn = false,
    this.wpsEnabled = false,
    this.clients = const [],
    this.capturedAt = '',
  });

  double get actualDownMbps => actualDownKbps / 1000.0;
  double get actualUpMbps => actualUpKbps / 1000.0;
  double get attainableDownMbps => attainableDownKbps / 1000.0;
  double get attainableUpMbps => attainableUpKbps / 1000.0;

  double computeHealthScore() {
    double score = 10.0;
    if (linkStatus.toLowerCase() != 'up' && linkStatus.isNotEmpty) {
      score -= 4.0;
    }
    if (snrDownDb > 0 && snrDownDb < 6.0) {
      score -= 2.0;
    } else if (snrDownDb >= 6.0 && snrDownDb < 9.0) {
      score -= 0.5;
    }
    if (crcDown > 100 || crcUp > 50) {
      score -= 2.0;
    } else if (crcDown > 0 || crcUp > 0) {
      score -= 0.5;
    }
    if (fecDown > 20000) {
      score -= 0.5;
    }
    if (wpsEnabled) {
      score -= 1.0;
    }
    if (wifi24On && wifi24Channel.isNotEmpty) {
      final ch = int.tryParse(wifi24Channel);
      if (ch != null && ch != 1 && ch != 6 && ch != 11) {
        score -= 0.5;
      }
    }
    if (!firewallOn && firewallLevel.isNotEmpty) {
      score -= 1.0;
    }
    return score.clamp(1.0, 10.0);
  }

  List<String> buildAdviceNotes() {
    final notes = <String>[];
    if (linkStatus.isNotEmpty && linkStatus.toLowerCase() != 'up') {
      notes.add('خط الـ DSL غير متصل حالياً — راجع سلك التليفون الأرضي.');
    }
    if (crcDown > 0 || crcUp > 0) {
      notes.add('يوجد أخطاء CRC ($crcDown/$crcUp) قد تسبب تقطيعاً — افحص السبلتر والسلك.');
    } else if (fecDown > 15000) {
      notes.add('أخطاء FEC مرتفعة قليلاً ($fecDown) — تشويش خفيف على السلك أو الفلتر، لكنها تُصحح تلقائياً.');
    }
    if (snrDownDb > 0 && snrDownDb < 7.0) {
      notes.add('هامش التشويش SNR منخفض (${snrDownDb.toStringAsFixed(1)} dB) — قد يفصل الخط عند الضغط.');
    }
    if (wifi24On && wifi24Channel.isNotEmpty) {
      final ch = int.tryParse(wifi24Channel);
      if (ch != null && ch != 1 && ch != 6 && ch != 11) {
        notes.add('قناة 2.4GHz ($wifi24Channel) متداخلة — الأفضل تثبيتها على 1 أو 6 أو 11.');
      }
    }
    if (wpsEnabled) {
      notes.add('خاصية WPS مفعلة — يُفضل إيقافها لحماية الواي فاي.');
    }
    if (notes.isEmpty && linkStatus.isNotEmpty) {
      notes.add('كل قراءات الخط والأمان ممتازة ولا توجد مشاكل واضحة.');
    }
    return notes;
  }

  Map<String, dynamic> toJson() => {
        'routerIp': routerIp,
        'model': model,
        'softwareVersion': softwareVersion,
        'linkStatus': linkStatus,
        'modulation': modulation,
        'actualDownKbps': actualDownKbps,
        'actualUpKbps': actualUpKbps,
        'attainableDownKbps': attainableDownKbps,
        'attainableUpKbps': attainableUpKbps,
        'snrDownDb': snrDownDb,
        'snrUpDb': snrUpDb,
        'attenuationDownDb': attenuationDownDb,
        'attenuationUpDb': attenuationUpDb,
        'crcDown': crcDown,
        'crcUp': crcUp,
        'fecDown': fecDown,
        'fecUp': fecUp,
        'uptime': uptime,
        'wifi24On': wifi24On,
        'wifi24Channel': wifi24Channel,
        'wifi24Ssid': wifi24Ssid,
        'wifi24Enc': wifi24Enc,
        'wifi5On': wifi5On,
        'wifi5Channel': wifi5Channel,
        'wifi5Ssid': wifi5Ssid,
        'wifi5Enc': wifi5Enc,
        'firewallOn': firewallOn,
        'firewallLevel': firewallLevel,
        'antiHackingOn': antiHackingOn,
        'wpsEnabled': wpsEnabled,
        'clients': clients.map((c) => c.toJson()).toList(),
        'capturedAt': capturedAt,
      };

  factory RouterLiveSnapshot.fromJson(Map<String, dynamic> j) => RouterLiveSnapshot(
        routerIp: j['routerIp']?.toString() ?? '192.168.1.1',
        model: j['model']?.toString() ?? '',
        softwareVersion: j['softwareVersion']?.toString() ?? '',
        linkStatus: j['linkStatus']?.toString() ?? '',
        modulation: j['modulation']?.toString() ?? '',
        actualDownKbps: (j['actualDownKbps'] as num?)?.toInt() ?? 0,
        actualUpKbps: (j['actualUpKbps'] as num?)?.toInt() ?? 0,
        attainableDownKbps: (j['attainableDownKbps'] as num?)?.toInt() ?? 0,
        attainableUpKbps: (j['attainableUpKbps'] as num?)?.toInt() ?? 0,
        snrDownDb: (j['snrDownDb'] as num?)?.toDouble() ?? 0,
        snrUpDb: (j['snrUpDb'] as num?)?.toDouble() ?? 0,
        attenuationDownDb: (j['attenuationDownDb'] as num?)?.toDouble() ?? 0,
        attenuationUpDb: (j['attenuationUpDb'] as num?)?.toDouble() ?? 0,
        crcDown: (j['crcDown'] as num?)?.toInt() ?? 0,
        crcUp: (j['crcUp'] as num?)?.toInt() ?? 0,
        fecDown: (j['fecDown'] as num?)?.toInt() ?? 0,
        fecUp: (j['fecUp'] as num?)?.toInt() ?? 0,
        uptime: j['uptime']?.toString() ?? '',
        wifi24On: j['wifi24On'] == true,
        wifi24Channel: j['wifi24Channel']?.toString() ?? '',
        wifi24Ssid: j['wifi24Ssid']?.toString() ?? '',
        wifi24Enc: j['wifi24Enc']?.toString() ?? '',
        wifi5On: j['wifi5On'] == true,
        wifi5Channel: j['wifi5Channel']?.toString() ?? '',
        wifi5Ssid: j['wifi5Ssid']?.toString() ?? '',
        wifi5Enc: j['wifi5Enc']?.toString() ?? '',
        firewallOn: j['firewallOn'] == true,
        firewallLevel: j['firewallLevel']?.toString() ?? '',
        antiHackingOn: j['antiHackingOn'] == true,
        wpsEnabled: j['wpsEnabled'] == true,
        clients: ((j['clients'] as List?) ?? [])
            .map((e) => RouterClientInfo.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        capturedAt: j['capturedAt']?.toString() ?? '',
      );
}

class WifiSsidProfile {
  final String id; // 'SSID1', 'SSID2', 'SSID5', 'SSID6'
  final String label;
  final String band; // '2.4GHz' | '5GHz'
  final String name;
  final String password;
  final bool enabled;
  final bool hidden;
  final bool clientIsolation;
  final double speedLimitMbps; // 0 = unlimited
  final int maxClients; // 0 = unlimited

  const WifiSsidProfile({
    required this.id,
    required this.label,
    required this.band,
    required this.name,
    this.password = '',
    this.enabled = false,
    this.hidden = false,
    this.clientIsolation = false,
    this.speedLimitMbps = 0,
    this.maxClients = 0,
  });

  WifiSsidProfile copyWith({
    String? name,
    String? password,
    bool? enabled,
    bool? hidden,
    bool? clientIsolation,
    double? speedLimitMbps,
    int? maxClients,
  }) =>
      WifiSsidProfile(
        id: id,
        label: label,
        band: band,
        name: name ?? this.name,
        password: password ?? this.password,
        enabled: enabled ?? this.enabled,
        hidden: hidden ?? this.hidden,
        clientIsolation: clientIsolation ?? this.clientIsolation,
        speedLimitMbps: speedLimitMbps ?? this.speedLimitMbps,
        maxClients: maxClients ?? this.maxClients,
      );

  String toWifiQrPayload() {
    final s = name.replaceAll(';', r'\;').replaceAll(':', r'\:');
    final p = password.replaceAll(';', r'\;').replaceAll(':', r'\:');
    final enc = password.isEmpty ? 'nopass' : 'WPA';
    return 'WIFI:T:$enc;S:$s;P:$p;H:${hidden ? 'true' : 'false'};;';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'band': band,
        'name': name,
        'password': password,
        'enabled': enabled,
        'hidden': hidden,
        'clientIsolation': clientIsolation,
        'speedLimitMbps': speedLimitMbps,
        'maxClients': maxClients,
      };

  factory WifiSsidProfile.fromJson(Map<String, dynamic> j) => WifiSsidProfile(
        id: j['id']?.toString() ?? 'SSID1',
        label: j['label']?.toString() ?? 'الشبكة الرئيسية',
        band: j['band']?.toString() ?? '2.4GHz',
        name: j['name']?.toString() ?? 'WE_WiFi',
        password: j['password']?.toString() ?? '',
        enabled: j['enabled'] == true,
        hidden: j['hidden'] == true,
        clientIsolation: j['clientIsolation'] == true,
        speedLimitMbps: (j['speedLimitMbps'] as num?)?.toDouble() ?? 0,
        maxClients: (j['maxClients'] as num?)?.toInt() ?? 0,
      );
}

class WhitelistEntry {
  final String mac;
  final String name;
  final String tag; // 'عائلة' | 'شغل' | 'ضيف' | 'كاميرا' | 'أخرى'
  final double speedLimitMbps; // 0 = unlimited
  final String addedAt;

  const WhitelistEntry({
    required this.mac,
    required this.name,
    this.tag = 'عائلة',
    this.speedLimitMbps = 0,
    this.addedAt = '',
  });

  bool get isRandomizedMac => RouterClientInfo.isMacLocallyAdministered(mac);

  WhitelistEntry copyWith({
    String? name,
    String? tag,
    double? speedLimitMbps,
  }) =>
      WhitelistEntry(
        mac: mac,
        name: name ?? this.name,
        tag: tag ?? this.tag,
        speedLimitMbps: speedLimitMbps ?? this.speedLimitMbps,
        addedAt: addedAt,
      );

  Map<String, dynamic> toJson() => {
        'mac': mac,
        'name': name,
        'tag': tag,
        'speedLimitMbps': speedLimitMbps,
        'addedAt': addedAt,
      };

  factory WhitelistEntry.fromJson(Map<String, dynamic> j) => WhitelistEntry(
        mac: j['mac']?.toString().toUpperCase() ?? '',
        name: j['name']?.toString() ?? 'جهاز مسموح',
        tag: j['tag']?.toString() ?? 'عائلة',
        speedLimitMbps: (j['speedLimitMbps'] as num?)?.toDouble() ?? 0,
        addedAt: j['addedAt']?.toString() ?? '',
      );
}

class UpgradeIdea {
  final int number;
  final String title;
  final String category;
  final String description;
  final bool implemented;

  const UpgradeIdea({
    required this.number,
    required this.title,
    required this.category,
    required this.description,
    required this.implemented,
  });
}

const List<UpgradeIdea> kFiftyUpgrades = [
  UpgradeIdea(number: 1, title: 'محرك تشفير TLS 1.0/1.1/1.2 مدمج', category: 'الاتصال', description: 'فتح الراوترات القديمة مثل ZTE/WE بدون خطأ ERR_SSL_VERSION_OR_CIPHER_MISMATCH.', implemented: true),
  UpgradeIdea(number: 2, title: 'تجاوز Legacy Renegotiation', category: 'الاتصال', description: 'حل مشكلة توقف التصفح مع سيرفرات ZTE Mini Web Server 2005.', implemented: true),
  UpgradeIdea(number: 3, title: 'توجيه الواي فاي المباشر مع باقة الموبايل', category: 'الاتصال', description: 'فتح الراوتر على الواي فاي حتى بدون إنترنت أثناء عمل باقة الهاتف.', implemented: true),
  UpgradeIdea(number: 4, title: 'اكتشاف IP البوابة التلقائي', category: 'الاتصال', description: 'قراءة Gateway IP تلقائياً بمجرد فتح التطبيق.', implemented: true),
  UpgradeIdea(number: 5, title: 'أزرار عناوين سريعة للراوترات', category: 'الاتصال', description: 'اختصارات 192.168.1.1 و 192.168.0.1 و 192.168.8.1 و 192.168.1.254.', implemented: true),
  UpgradeIdea(number: 6, title: 'التحديث الذاتي من GitHub في الخلفية', category: 'التحديثات', description: 'فحص الإصدارات وتحميل ملف APK الجديد أوتوماتيكياً في ثوانٍ.', implemented: true),
  UpgradeIdea(number: 7, title: 'مؤشر الدائرة الحمراء وزرار حدّث الآن', category: 'التحديثات', description: 'دائرة حمراء واضحة مع نسبة التحميل وتثبيت فوري بضغطة زر.', implemented: true),
  UpgradeIdea(number: 8, title: 'عرض رقم الإصدار ورقم التحديث', category: 'التحديثات', description: 'إظهار v3.0.0 ورقم التحديث في الشريط العلوي دائماً.', implemented: true),
  UpgradeIdea(number: 9, title: 'باركود QR ولينك التحميل والمشاركة', category: 'التحديثات', description: 'توليد باركود للتحميل المباشر ونسخ رابط المتصفح وGitHub.', implemented: true),
  UpgradeIdea(number: 10, title: 'نسخة مخصصة للتجار والفنيين', category: 'التجار', description: 'إصدار مستقل للتجار مع حافظة عملاء وتوليد بطاقات وكلمات سر.', implemented: true),
  UpgradeIdea(number: 11, title: 'خزنة حفظ الراوترات وكلمات السر', category: 'الخزنة', description: 'حفظ اسم الراوتر وIP وبيانات الدخول وباسورد الواي فاي لكل موقع.', implemented: true),
  UpgradeIdea(number: 12, title: 'ملء تلقائي لبيانات الدخول في المتصفح', category: 'الخزنة', description: 'حقن اسم المستخدم وكلمة المرور داخل صفحة الراوتر بضغطة واحدة.', implemented: true),
  UpgradeIdea(number: 13, title: 'توليد باركود QR لشبكة الواي فاي', category: 'الباركود', description: 'باركود قياسي للاتصال بالواي فاي بمسحة كاميرا بدون كتابة الباسورد.', implemented: true),
  UpgradeIdea(number: 14, title: 'ماسح الباركود بالكاميرا', category: 'الباركود', description: 'قراءة باركود الواي فاي أو استيكر الراوتر وحفظه مباشرة في الخزنة.', implemented: true),
  UpgradeIdea(number: 15, title: 'فحص الأجهزة المتصلة بالشبكة', category: 'الشبكة والحظر', description: 'مسح سريع لـ 254 IP واكتشاف الأجهزة النشطة وزمن الاستجابة.', implemented: true),
  UpgradeIdea(number: 16, title: 'تمييز الراوتر وموبايلك تلقائياً', category: 'الشبكة والحظر', description: 'توضيح البوابة الرئيسية وهاتفك الحالي في قائمة المتصلين.', implemented: true),
  UpgradeIdea(number: 17, title: 'معرفة نوع/ماركة الجهاز عبر MAC', category: 'الشبكة والحظر', description: 'تخمين الشركة المصنعة (Apple, Samsung, Xiaomi, ZTE, TP-Link...) عند توفر الـ MAC.', implemented: true),
  UpgradeIdea(number: 18, title: 'تسمية مخصصة للأجهزة المتصلة', category: 'الشبكة والحظر', description: 'إعطاء اسم مميز لكل جهاز (موبايل أحمد، شاشة، لابتوب) وحفظه.', implemented: true),
  UpgradeIdea(number: 19, title: 'قائمة سجل الحظر ونسخ MAC السريع', category: 'الشبكة والحظر', description: 'نسخ عنوان MAC أو IP بضغطة وإضافته لقائمة المحظورين.', implemented: true),
  UpgradeIdea(number: 20, title: 'دليل واختصارات حظر الأجهزة في الراوتر', category: 'الشبكة والحظر', description: 'مسارات مباشرة لقائمة MAC Filter حسب نوع الراوتر.', implemented: true),
  UpgradeIdea(number: 21, title: 'قياس سرعة التحميل والـ Ping الحقيقي', category: 'السرعة', description: 'اختبار فعلي لسرعة الإنترنت وزمن الاستجابة من الموبايل.', implemented: true),
  UpgradeIdea(number: 22, title: 'حاسبة تحديد وتوزيع السرعة QoS', category: 'السرعة', description: 'حساب الحد الأقصى المناسب لكل مستخدم بالكيلوبت والميجابايت.', implemented: true),
  UpgradeIdea(number: 23, title: 'حاسبة استهلاك الباقة الشهرية', category: 'السرعة', description: 'معرفة الاستهلاك بالساعة بناءً على السرعة المحددة.', implemented: true),
  UpgradeIdea(number: 24, title: 'دليل تحديد السرعة في راوترات WE/ZTE', category: 'السرعة', description: 'خطوات تقليل طاقة البث و802.11b/g داخل الراوتر.', implemented: true),
  UpgradeIdea(number: 25, title: 'مؤشر قوة إشارة الواي فاي dBm وسرعة الربط', category: 'الشبكة والحظر', description: 'عرض جودة الإشارة وسرعة الربط بالميجا ونوع الاتصال.', implemented: true),
  UpgradeIdea(number: 26, title: 'تصدير نسخة احتياطية JSON', category: 'الخزنة', description: 'حفظ ومشاركة كل الراوترات المحفوظة واستعادتها على أي موبايل.', implemented: true),
  UpgradeIdea(number: 27, title: 'مشاركة بيانات الراوتر برسالة واتساب جاهزة', category: 'التجار', description: 'صانع رسالة جاهزة للعميل تشمل الشبكة والباسورد ولينك التطبيق.', implemented: true),
  UpgradeIdea(number: 28, title: 'مولد كلمات سر قوية للواي فاي والأدمن', category: 'الأمان', description: 'توليد باسوردات عشوائية قوية آمنة بضغطة واحدة.', implemented: true),
  UpgradeIdea(number: 29, title: 'اختصار التكبير والتنبيهات داخل المتصفح', category: 'الاتصال', description: 'دعم Pinch-to-Zoom وتنبيهات JavaScript وزر الرجوع والتحديث.', implemented: true),
  UpgradeIdea(number: 30, title: 'التبديل السريع بين الوضع العادي ووضع التجار', category: 'التجار', description: 'تخصيص الواجهة والأدوات حسب احتياج الفني أو المستخدم.', implemented: true),
  UpgradeIdea(number: 31, title: 'دعم الاتصال المباشر عبر HTTP و HTTPS تلقائياً', category: 'الاتصال', description: 'اكتشاف تلقائي للبروتوكول لراوترات TP-Link و D-Link و Huawei و ZTE.', implemented: true),
  UpgradeIdea(number: 32, title: 'واجهة ألوان فاتحة مريحة وعصرية', category: 'الواجهة', description: 'تصميم نهاري فاتح بألوان هادئة واضحة بدون خلفيات داكنة.', implemented: true),
  UpgradeIdea(number: 33, title: 'البحث الفوري داخل خزنة الراوترات', category: 'الخزنة', description: 'تصفية الراوترات باسم العميل أو المكان أو الـ IP.', implemented: true),
  UpgradeIdea(number: 34, title: 'حفظ اشتراك الخط الأرضي @tedata.net.eg', category: 'الخزنة', description: 'تخزين اسم مستخدم خط الإنترنت الأرضي بجانب باسورد الواي فاي.', implemented: true),
  UpgradeIdea(number: 35, title: 'توثيق مفتاح التوقيع الدائم للتحديثات', category: 'التحديثات', description: 'تحديث سلس فوق النسخة القديمة بدون الحاجة لحذف التطبيق.', implemented: true),
  UpgradeIdea(number: 36, title: 'منبه جدولة قياس السرعة كل دقيقة أو عشوائي', category: 'السرعة الذكية', description: 'تشغيل عدة قياسات تلقائية بفاصل زمني محدد أو عشوائي خلال الساعة.', implemented: true),
  UpgradeIdea(number: 37, title: 'جدول نتائج القياس النهائي بالوقت والسرعة', category: 'السرعة الذكية', description: 'عرض ساعة كل قياس وحالة الاتصال والسرعة والبينج وعدد المتصلين.', implemented: true),
  UpgradeIdea(number: 38, title: 'التحليل الذكي لسبب ضعف النت (ضغط vs شركة)', category: 'السرعة الذكية', description: 'يحدد إن كان الضعف بسبب زحمة المتصلين أم جودة الخط وخدمة العملاء.', implemented: true),
  UpgradeIdea(number: 39, title: 'دعم كابل OTG (USB-to-LAN و USB Modem)', category: 'OTG والسعودية', description: 'توجيه الاتصال تلقائياً عبر كابل OTG Ethernet وقراءة أجهزة USB.', implemented: true),
  UpgradeIdea(number: 40, title: 'فاحص بيانات الراوتر والإصدار والتحديثات', category: 'OTG والسعودية', description: 'قراءة الموديل والإصدار وحالة الشريحة والتحديثات لراوترات Huawei/ZTE.', implemented: true),
  UpgradeIdea(number: 41, title: 'تقرير تشخيص فوري للنسخ واللصق للمساعد', category: 'OTG والسعودية', description: 'تجميع بيانات الراوتر والـ USB/PIN في رسالة واحدة لإرسالها هنا.', implemented: true),
  UpgradeIdea(number: 42, title: 'أدوات رواتر السعودية وبيانات APN المصرية', category: 'OTG والسعودية', description: 'دعم راوترات STC/Mobily/Zain وإدخال أوامر AT وأكواد فك الشفرة ونقاط APN.', implemented: true),
  UpgradeIdea(number: 43, title: 'تصغير حجم APK إلى ~23MB (arm64) للتحديث في ثوانٍ', category: 'التحديثات', description: 'تقليل حجم النسخة للثلاث أضعاف لسرعة التحميل والتحديث.', implemented: true),
  UpgradeIdea(number: 44, title: 'تطبيق كمبيوتر محدث بنسخة EXE ولوحة تحكم شاملة', category: 'الكمبيوتر', description: 'تحديث برنامج الكمبيوتر مع لوحة قياس سرعة وفحص راوتر وإدارة كاملة.', implemented: true),
  UpgradeIdea(number: 45, title: 'فاحص سبب عدم الفتح (كابل vs واي فاي مقفول)', category: 'الاتصال', description: 'إرشاد واضح عند رفض الراوتر للدخول عبر الواي فاي وتوجيه للكابل مرة واحدة.', implemented: true),
  UpgradeIdea(number: 46, title: 'أزرار اختصار سريعة لصفحات ZTE/Huawei', category: 'الاتصال', description: 'اختصارات جوه المتصفح للوصول لصفحة الواي فاي والحظر وإعادة التشغيل.', implemented: true),
  UpgradeIdea(number: 47, title: 'فاحص إشارة 4G/5G (RSRP / SINR)', category: 'OTG والسعودية', description: 'قراءة قوة برج الشبكة للراوترات الهوائية لتحديد أفضل مكان للراوتر.', implemented: true),
  UpgradeIdea(number: 48, title: 'سحب المتصلين مباشرة من صفحة الراوتر عبر JS', category: 'الشبكة والحظر', description: 'زر لاستخراج جدول الأجهزة والماكات من صفحة الراوتر المفتوحة.', implemented: true),
  UpgradeIdea(number: 49, title: 'حفظ سجل نتائج السرعة الأخيرة للمقارنة', category: 'السرعة الذكية', description: 'الاحتفاظ بآخر جدول قياس ومقارنته بعد ضبط الشبكة أو تغيير القناة.', implemented: true),
  UpgradeIdea(number: 50, title: 'دعم فحص البوابة التلقائي عبر OTG أو Wi-Fi', category: 'OTG والسعودية', description: 'اكتشاف عنوان الراوتر سواء كنت موصل كابل OTG أو واي فاي.', implemented: true),
];

const List<UpgradeIdea> kSecondFiftySuggestions = [
  UpgradeIdea(number: 51, title: 'استخراج أرقام خط الـ DSL (SNR / Attenuation) آلياً', category: 'خط الأرضي', description: 'تحليل جودة السلك الأرضي وإخبارك إذا كان فيه لحام أو تشويش.', implemented: false),
  UpgradeIdea(number: 52, title: 'اختبار خدمة العملاء التلقائي (تجهيز شكوى رقمية)', category: 'السرعة الذكية', description: 'تصدير جدول السرعات PDF/صورة باسم المشترك لإرفاقه لشكوى WE.', implemented: false),
  UpgradeIdea(number: 53, title: 'حظر جهاز بضغطة واحدة عبر Session API للراوتر', category: 'الحظر الذكي', description: 'تنفيذ حظر الـ MAC في الخلفية لراوترات ZTE H108N/H168N بدون فتح المتصفح.', implemented: false),
  UpgradeIdea(number: 54, title: 'وضع القائمة البيضاء السريعة (Whitelist)', category: 'الحظر الذكي', description: 'السماح فقط لأجهزة البيت المسجلة ومنع أي جهاز آخر تلقائياً.', implemented: false),
  UpgradeIdea(number: 55, title: 'تحديد أقصى عدد للمتصلين Max Clients من الواجهة', category: 'الحظر الذكي', description: 'اختيار رقم من شريط تمرير وتطبيقه فوراً على الراوتر.', implemented: false),
  UpgradeIdea(number: 56, title: 'خدمة مراقبة في الخلفية عند دخول جهاز غريب', category: 'الأمان', description: 'إشعار فوري بصوت تنبيه لو ظهر MAC جديد غير معروف على الواي فاي.', implemented: false),
  UpgradeIdea(number: 57, title: 'مؤقت ذكي لفتح وإغلاق الواي فاي بالجدول', category: 'المؤقت', description: 'برمجة أوقات نوم وتشغيل أوتوماتيكية للراوترات الداعمة للجدولة.', implemented: false),
  UpgradeIdea(number: 58, title: 'فك شفرة مودمات Huawei E5577/B315 عبر USB OTG التلقائي', category: 'رواتر السعودية', description: 'إرسال سلسلة AT^CARDLOCK و NCK أوتوماتيكياً للراوترات التي تدعم منفذ AT.', implemented: false),
  UpgradeIdea(number: 59, title: 'قاعدة بيانات أوفلاين لأشهر فيرموير رواتر السعودية', category: 'رواتر السعودية', description: 'معرفة موديل الراوتر السعودي من رقم الإصدار وطريقة فتحه المعتمدة.', implemented: false),
  UpgradeIdea(number: 60, title: 'تثبيت ترددات الـ 4G/5G (Band Lock B1/B3/B28/B40/n78)', category: 'رواتر السعودية', description: 'اختيار أفضل تردد برج لمصر (WE/Vodafone/Orange/Etisalat) لرفع السرعة.', implemented: false),
  UpgradeIdea(number: 61, title: 'أداة ضبط APN تلقائي بضغطة واحدة لراوترات Huawei HiLink', category: 'رواتر السعودية', description: 'إرسال إعدادات APN للشريحة المصرية مباشرة عبر API الراوتر.', implemented: false),
  UpgradeIdea(number: 62, title: 'مقياس اتجاه البرج (Cell Tower Compass)', category: 'رواتر السعودية', description: 'نغمة صوتية تزيد كلما تحسّن RSRP/SINR أثناء توجيه الراوتر عند الشباك.', implemented: false),
  UpgradeIdea(number: 63, title: 'استخراج رقم IMEI و S/N وحساب أكواد Algo V1/V2/V3 القديمة', category: 'رواتر السعودية', description: 'حساب كود فك التشفير للراوترات القديمة التي تعتمد خوارزمية Huawei V1/V2/V3.', implemented: false),
  UpgradeIdea(number: 64, title: 'ربط حساب My WE لعرض رصيد الباقة الفعلي بالجيجابايت', category: 'الاستهلاك', description: 'قراءة الجيجات المتبقية وتاريخ التجديد بجانب عداد الراوتر.', implemented: false),
  UpgradeIdea(number: 65, title: 'منبّه تجاوز الاستهلاك اليومي للباقة', category: 'الاستهلاك', description: 'تحذير عند سحب أكثر من X جيجابايت في اليوم الواحد.', implemented: false),
  UpgradeIdea(number: 66, title: 'رسم بياني لسجل السرعات اليومي والأسبوعي', category: 'السرعة الذكية', description: 'تحديد أوقات الذروة التي تنخفض فيها سرعة الشركة يومياً.', implemented: false),
  UpgradeIdea(number: 67, title: 'اختبار ثبات البينج للألعاب (PUBG / Valorant Jitter)', category: 'السرعة الذكية', description: 'قياس Packet Loss وتقلب البينج طوال 60 ثانية.', implemented: false),
  UpgradeIdea(number: 68, title: 'محلل زحمة قنوات الواي فاي القريبة (Wi-Fi Channel Scan)', category: 'تحسين الواي فاي', description: 'كشف شبكات الجيران وترشيح القناة الأقل تداخلاً.', implemented: false),
  UpgradeIdea(number: 69, title: 'زرار تغيير DNS للأمان وحجب الإعلانات (AdGuard/CleanBrowsing)', category: 'الأمان', description: 'تطبيق DNS عائلي أو سريع للألعاب بضغطة واحدة داخل الراوتر.', implemented: false),
  UpgradeIdea(number: 70, title: 'درجة أمان الراوتر من 100% مع قائمة فحص', category: 'الأمان', description: 'مراجعة كلمة سر الأدمن، WPS، التشفير WPA2/WPA3، وغلق الإدارة عن بعد.', implemented: false),
  UpgradeIdea(number: 71, title: 'تعطيل ثغرة WPS بضغطة واحدة', category: 'الأمان', description: 'منع برامج تخمين PIN الشهيرة من اختراق الواي فاي.', implemented: false),
  UpgradeIdea(number: 72, title: 'تفعيل شبكة الضيوف المؤقتة بمؤقت إغلاق', category: 'الواي فاي', description: 'فتح شبكة للضيوف بسرعة محددة وتغلق بعد ساعة أو ساعتين.', implemented: false),
  UpgradeIdea(number: 73, title: 'فحص أجهزة المقوّيات Access Points تلقائياً', category: 'الشبكة', description: 'اكتشاف وفتح صفحات جميع أجهزة TP-Link/Tenda الموصلة بالراوتر.', implemented: false),
  UpgradeIdea(number: 74, title: 'طباعة ملصق QR للواي فاي على طابعة Xprinter الحرارية', category: 'التجار', description: 'طباعة فورية لكارت الواي فاي بالباركود من نسخة التجار والكمبيوتر.', implemented: false),
  UpgradeIdea(number: 75, title: 'تصدير كارت تسليم صورة PNG للعميل باسم التاجر', category: 'التجار', description: 'تصميم بطاقة جاهزة بشعار التاجر لإرسالها للعميل عبر واتساب.', implemented: false),
  UpgradeIdea(number: 76, title: 'سجل صيانة وفواتير راوترات العملاء للتجار', category: 'التجار', description: 'تسجيل تكلفة الصيانة وتغيير السوفت أو فك التشفير لكل عميل.', implemented: false),
  UpgradeIdea(number: 77, title: 'تنبيهات تجديد الباقات الشهرية لعملاء التاجر', category: 'التجار', description: 'قائمة بالعملاء الموشكين على موعد التجديد.', implemented: false),
  UpgradeIdea(number: 78, title: 'قوالب إعداد 1-Click Setup لراوترات العملاء الجدد', category: 'التجار', description: 'تجهيز خط WE + اسم شبكة + باسورد + أمان في خطوة واحدة.', implemented: false),
  UpgradeIdea(number: 79, title: 'ربط فوري بين الموبايل والكمبيوتر عبر Wi-Fi/QR', category: 'التزامن', description: 'نقل كل الراوترات المحفوظة والباسوردات بين Windows والأندرويد.', implemented: false),
  UpgradeIdea(number: 80, title: 'نسخ احتياطي مشفر على Google Drive', category: 'النسخ الاحتياطي', description: 'حفظ قاعدة بيانات التجار والراوترات آمنة عند تغيير الهاتف.', implemented: false),
  UpgradeIdea(number: 81, title: 'قفل خزنة كلمات السر بالبصمة أو PIN', category: 'الأمان', description: 'حماية بيانات دخول الراوترات والعملاء ببصمة الهاتف.', implemented: false),
  UpgradeIdea(number: 82, title: 'استخراج ونسخ ملف إعدادات الراوتر (Config Backup)', category: 'الراوتر', description: 'حفظ ملف `config.bin` قبل عمل Reset أو تجربة إعدادات جديدة.', implemented: false),
  UpgradeIdea(number: 83, title: 'سجل تاريخي لتغيير كلمات سر الواي فاي', category: 'الخزنة', description: 'الرجوع لأي باسورد قديم تم تغييره سابقاً بسهولة.', implemented: false),
  UpgradeIdea(number: 84, title: 'فاحص البورتات المفتوحة وجدار الحماية', category: 'الأمان', description: 'التأكد من إغلاق Telnet/SSH/TR-069 غير المرغوب فيها.', implemented: false),
  UpgradeIdea(number: 85, title: 'مراقب استهلاك كل جهاز عبر QoS (في الراوترات المدعومة)', category: 'الاستهلاك', description: 'معرفة من يسحب الباقة أكثر من بين المتصلين.', implemented: false),
  UpgradeIdea(number: 86, title: 'تحكم بالصوت لأوامر الراوتر السريعة', category: 'الواجهة', description: 'قل "قيس السرعة" أو "افحص المتصلين" لتنفيذ الأمر فوراً.', implemented: false),
  UpgradeIdea(number: 87, title: 'ودجت الشاشة الرئيسية للموبايل (Home Widget)', category: 'الواجهة', description: 'عرض السرعة وعدد المتصلين وزر فتح الراوتر خارج التطبيق.', implemented: false),
  UpgradeIdea(number: 88, title: 'ترجمة فورية للقوائم الإنجليزية داخل أي راوتر', category: 'الواجهة', description: 'سكربت حقن داخل WebView يحوّل الكلمات الصعبة للعربي الواضح.', implemented: false),
  UpgradeIdea(number: 89, title: 'مكتشف كابلات OTG التالفة أو ضعف التوصيل', category: 'OTG', description: 'اختبار سرعة منفذ OTG Ethernet (100Mbps vs 1Gbps) وجودة السلك.', implemented: false),
  UpgradeIdea(number: 90, title: 'إعادة تسمية الشبكة وإخفائها بضغطة واحدة', category: 'الواي فاي', description: 'شاشة عربية مستقلة لتعديل SSID وإخفاء الشبكة.', implemented: false),
  UpgradeIdea(number: 91, title: 'إعادة تشغيل الراوتر أوتوماتيكياً عند انقطاع النت (Watchdog)', category: 'الأتمتة', description: 'اختبار الاتصال وإعادة تشغيل الراوتر إذا علق.', implemented: false),
  UpgradeIdea(number: 92, title: 'إظهار نوع الشريحة (4G/5G/ADSL/VDSL/FTTH)', category: 'التشخيص', description: 'تحديد نوع تقنية الخط تلقائياً من قراءات الراوتر.', implemented: false),
  UpgradeIdea(number: 93, title: 'حفظ صور استيكر ظهر الراوتر مع كل ملف بالخزنة', category: 'الخزنة', description: 'تصوير ورقة ظهر الراوتر وإرفاقها ببياناته للرجوع إليها لاحقاً.', implemented: false),
  UpgradeIdea(number: 94, title: 'حاسبة تكلفة التوصيل والصيانة للتجار', category: 'التجار', description: 'تحديد التسعير وحساب الربح في نسخة التجار.', implemented: false),
  UpgradeIdea(number: 95, title: 'تنزيل تحديثات التطبيق عبر P2P Wi-Fi Direct بين الهواتف', category: 'التحديثات', description: 'إرسال التحديث من هاتف تاجر لهاتف عميل بدون استهلاك باقة.', implemented: false),
  UpgradeIdea(number: 96, title: 'تقرير فحص كامل PDF للمحلات والشركات', category: 'التجار', description: 'تسليم العميل تقرير أمان وسرعة واستقرار الشبكة.', implemented: false),
  UpgradeIdea(number: 97, title: 'منع الأجهزة الجديدة تلقائياً فور ظهورها (Lockdown Mode)', category: 'الحظر الذكي', description: 'إغلاق الشبكة ضد أي ضيوف جدد أثناء ساعات العمل.', implemented: false),
  UpgradeIdea(number: 98, title: 'دعم راوترات MikroTik و Ubiquiti للموزعين', category: 'التجار', description: 'واجهة مبسطة لفتح ومتابعة راوترات الشبكات التجارية.', implemented: false),
  UpgradeIdea(number: 99, title: 'فاحص فيرموير وتنبيه ثغرات الراوترات القديمة', category: 'الأمان', description: 'تحذير إذا كان إصدار السوفت وير به ثغرة مشهورة وطريقة غلقها.', implemented: false),
  UpgradeIdea(number: 100, title: 'مركز مساعدة وتواصل مباشر بالعامية مع الذكاء الاصطناعي', category: 'الدعم', description: 'نسخ التقرير والتحدث خطوة بخطوة لحل أي مشكلة شبكة في ثوانٍ.', implemented: false),
];

List<UpgradeIdea> get kAllHundredUpgrades => [...kFiftyUpgrades, ...kSecondFiftySuggestions];

class MikrotikConfig {
  final String host;
  final int port;
  final bool useHttps;
  final String username;
  final String password;
  final String hotspotServer;
  final String networkName;

  const MikrotikConfig({
    this.host = '192.168.88.1',
    this.port = 80,
    this.useHttps = false,
    this.username = 'admin',
    this.password = '',
    this.hotspotServer = 'all',
    this.networkName = 'شبكة المايكروتيك',
  });

  String get baseUrl => '${useHttps ? 'https' : 'http'}://$host:$port';

  Map<String, dynamic> toJson() => {
        'host': host,
        'port': port,
        'useHttps': useHttps,
        'username': username,
        'password': password,
        'hotspotServer': hotspotServer,
        'networkName': networkName,
      };

  factory MikrotikConfig.fromJson(Map<String, dynamic> j) => MikrotikConfig(
        host: j['host']?.toString() ?? '192.168.88.1',
        port: (j['port'] as num?)?.toInt() ?? 80,
        useHttps: j['useHttps'] == true,
        username: j['username']?.toString() ?? 'admin',
        password: j['password']?.toString() ?? '',
        hotspotServer: j['hotspotServer']?.toString() ?? 'all',
        networkName: j['networkName']?.toString() ?? 'شبكة المايكروتيك',
      );
}

class MikrotikVoucher {
  final String code;
  final String password;
  final String profile;
  final String rateLimit;
  final String timeLimit;
  final String dataLimit;
  final double price;
  final String createdAt;
  final String batchName;

  const MikrotikVoucher({
    required this.code,
    this.password = '',
    required this.profile,
    required this.rateLimit,
    required this.timeLimit,
    required this.dataLimit,
    this.price = 0,
    this.createdAt = '',
    this.batchName = '',
  });

  String toRscLine() {
    final pPart = password.isNotEmpty ? ' password="$password"' : ' password=""';
    final lTime = timeLimit.isNotEmpty && timeLimit != 'غير محدود' ? ' limit-uptime="$timeLimit"' : '';
    final lBytes = dataLimit.isNotEmpty && dataLimit != 'غير محدود' ? ' limit-bytes-total=$dataLimit' : '';
    final comment = batchName.isNotEmpty ? ' comment="$batchName | ${price.toStringAsFixed(0)}EGP"' : '';
    return '/ip hotspot user add name="$code"$pPart profile="$profile"$lTime$lBytes$comment';
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'password': password,
        'profile': profile,
        'rateLimit': rateLimit,
        'timeLimit': timeLimit,
        'dataLimit': dataLimit,
        'price': price,
        'createdAt': createdAt,
        'batchName': batchName,
      };

  factory MikrotikVoucher.fromJson(Map<String, dynamic> j) => MikrotikVoucher(
        code: j['code']?.toString() ?? '',
        password: j['password']?.toString() ?? '',
        profile: j['profile']?.toString() ?? 'default',
        rateLimit: j['rateLimit']?.toString() ?? '',
        timeLimit: j['timeLimit']?.toString() ?? 'غير محدود',
        dataLimit: j['dataLimit']?.toString() ?? 'غير محدود',
        price: (j['price'] as num?)?.toDouble() ?? 0,
        createdAt: j['createdAt']?.toString() ?? '',
        batchName: j['batchName']?.toString() ?? '',
      );
}

const List<UpgradeIdea> kMikrotikFiftyIdeas = [
  UpgradeIdea(number: 1, title: 'الاتصال المباشر بـ RouterOS REST API', category: 'الاتصال', description: 'ربط مباشر وسريع مع أجهزة MikroTik الحديثة (v7+) عبر HTTP/HTTPS.', implemented: true),
  UpgradeIdea(number: 2, title: 'مراقبة CPU وRAM وUptime وإصدار RouterOS', category: 'المراقبة', description: 'عرض حالة السيرفر بالكامل وموديل البوردة لحظياً.', implemented: true),
  UpgradeIdea(number: 3, title: 'توليد دفعات كروت Hotspot حتى 100 كارت', category: 'الكروت', description: 'إنشاء كروت أرقام أو حروف وأرقام ببادئة مخصصة في ثوانٍ.', implemented: true),
  UpgradeIdea(number: 4, title: 'حساب سعر الكارت وإجمالي مبيعات الدفعة', category: 'الكروت', description: 'متابعة أرباح كل دفعة كروت مباشرة داخل التطبيق.', implemented: true),
  UpgradeIdea(number: 5, title: 'تصدير سكربت .rsc جاهز للـ Terminal', category: 'الكروت', description: 'نسخ أوامر /ip hotspot user add ولصقها مباشرة في WinBox.', implemented: true),
  UpgradeIdea(number: 6, title: 'إضافة الكروت مباشرة إلى MikroTik عبر API', category: 'الكروت', description: 'رفع الدفعة كاملة أوتوماتيكياً للسيرفر بضغطة واحدة.', implemented: true),
  UpgradeIdea(number: 7, title: 'كروت بباركود QR للدخول الفوري', category: 'الكروت', description: 'طباعة أو مشاركة QR للعميل لتسهيل الاستخدام.', implemented: true),
  UpgradeIdea(number: 8, title: 'مراقبة المتصلين النشطين في Hotspot', category: 'المراقبة', description: 'عرض الاسم والـ IP والـ MAC ومدة الاتصال واستهلاك كل عميل.', implemented: true),
  UpgradeIdea(number: 9, title: 'طرد/فصل أي مستخدم بضغطة واحدة', category: 'التحكم', description: 'إنهاء جلسة أي عميل من قائمة Active فوراً.', implemented: true),
  UpgradeIdea(number: 10, title: 'عرض DHCP Leases بأسماء الأجهزة الحقيقية', category: 'المراقبة', description: 'سحب host-name الحقيقي لكل جهاز متصل على الشبكة.', implemented: true),
  UpgradeIdea(number: 11, title: 'أوامر Simple Queue جاهزة لتحديد السرعة', category: 'السرعات', description: 'توليد ونسخ أوامر تحديد سرعة الرفع والتحميل لكل عميل.', implemented: true),
  UpgradeIdea(number: 12, title: 'حفظ سجل دفعات الكروت محلياً', category: 'الكروت', description: 'الرجوع لأي دفعة كروت سابقة وطباعتها أو مشاركتها.', implemented: true),
  UpgradeIdea(number: 13, title: 'قوالب جاهزة للباقات (ساعة/يوم/أسبوع/شهر)', category: 'الكروت', description: 'ضبط المدة والحجم والسعر والسرعة بضغطة واحدة.', implemented: true),
  UpgradeIdea(number: 14, title: 'مشاركة كارت واحد أو الدفعة عبر واتساب', category: 'الكروت', description: 'تجهيز رسالة منظمة للعملاء أو الموزعين.', implemented: true),
  UpgradeIdea(number: 15, title: 'اختصارات أوامر WinBox/Terminal المهمة', category: 'التحكم', description: 'أوامر فحص، إعادة تشغيل، ونسخ احتياطي جاهزة للنسخ.', implemented: true),
  UpgradeIdea(number: 16, title: 'ربط بروتوكول MikroTik API القديم (8728)', category: 'الاتصال', description: 'دعم راوترات RouterOS v6 التي لا تحتوي REST API.', implemented: false),
  UpgradeIdea(number: 17, title: 'طباعة الكروت على طابعة Xprinter الحرارية', category: 'الطباعة', description: 'طباعة رول كروت مباشر عبر Bluetooth/USB من الموبايل.', implemented: false),
  UpgradeIdea(number: 18, title: 'تصميم كروت PDF احترافية بشعار الشبكة', category: 'الطباعة', description: 'ورقة A4 تحتوي 20–40 كارت جاهزة للقص والتوزيع.', implemented: false),
  UpgradeIdea(number: 19, title: 'تحديد سعر خاص للموزعين وحساب العمولة', category: 'المبيعات', description: 'إدارة حسابات الموزعين والمديونيات الشهرية.', implemented: false),
  UpgradeIdea(number: 20, title: 'تقرير مبيعات يومي وأسبوعي وشهري', category: 'المبيعات', description: 'رسوم بيانية لأكثر الباقات مبيعاً وأعلى الأيام دخلاً.', implemented: false),
  UpgradeIdea(number: 21, title: 'حذف الكروت المنتهية تلقائياً بضغطة', category: 'الكروت', description: 'تنظيف السيرفر من المستخدمين المنتهية صلاحيتهم.', implemented: false),
  UpgradeIdea(number: 22, title: 'تجديد باقة عميل PPPoE بنقرة واحدة', category: 'PPPoE', description: 'إعادة تفعيل الحساب وتمديد الصلاحية شهرياً.', implemented: false),
  UpgradeIdea(number: 23, title: 'فصل وتعليق اشتراك عميل PPPoE مؤقتاً', category: 'PPPoE', description: 'تحويله لبروفايل منتهي مع رسالة تذكير بالسداد.', implemented: false),
  UpgradeIdea(number: 24, title: 'تغيير سرعة عميل معين أثناء الاستخدام', category: 'السرعات', description: 'تعديل Simple Queue مباشرة من شاشة المتصلين.', implemented: false),
  UpgradeIdea(number: 25, title: 'نظام سرعات ذكية (Burst Speed)', category: 'السرعات', description: 'رفع السرعة أول ثوانٍ للتصفح ثم تثبيتها للتحميل.', implemented: false),
  UpgradeIdea(number: 26, title: 'جدولة سرعات الليل والنهار (Night Boost)', category: 'السرعات', description: 'مضاعفة السرعة للعملاء تلقائياً بعد منتصف الليل.', implemented: false),
  UpgradeIdea(number: 27, title: 'مراقبة سحب كل خط WAN بالرسم البياني', category: 'المراقبة', description: 'متابعة Traffic Live على جميع البورتات لحظياً.', implemented: false),
  UpgradeIdea(number: 28, title: 'تنبيه فوري عند فصل خط إنترنت WAN', category: 'المراقبة', description: 'إشعار على الموبايل فوراً لو انقطع أحد خطوط الدمج.', implemented: false),
  UpgradeIdea(number: 29, title: 'إدارة دمج الخطوط PCC ومراقبة الفيل أوفر', category: 'الدمج', description: 'معرفة أي خط واقع أو ضعيف في سيرفر الدمج.', implemented: false),
  UpgradeIdea(number: 30, title: 'مراقبة درجة حرارة وفولت المايكروتيك', category: 'المراقبة', description: 'تحذير مبكر لو ارتفعت حرارة السيرفر في الصيف.', implemented: false),
  UpgradeIdea(number: 31, title: 'مراقبة قائمة Host وربط IP بالـ MAC', category: 'الأمان', description: 'تفعيل IP Binding (Bypassed / Blocked) بضغطة.', implemented: false),
  UpgradeIdea(number: 32, title: 'منع مشاركة الإنترنت من عميل لآخر (TTL=1)', category: 'الأمان', description: 'قواعد جاهزة لمنع عمل هوت سبوت فرعي من كارت واحد.', implemented: false),
  UpgradeIdea(number: 33, title: 'حظر المواقع والتطبيقات (Facebook/TikTok/PUBG)', category: 'التحكم', description: 'قواعد Firewall Address List مخصصة لكل باقة.', implemented: false),
  UpgradeIdea(number: 34, title: 'حظر برامج NetCut و ARP Spoofing', category: 'الأمان', description: 'تفعيل حماية ARP و Port Security على البريدج.', implemented: false),
  UpgradeIdea(number: 35, title: 'تخصيص صفحة دخول الهوت سبوت من الموبايل', category: 'الهوت سبوت', description: 'تعديل اسم الشبكة ورقم الدعم والألوان بسهولة.', implemented: false),
  UpgradeIdea(number: 36, title: 'ميزة الكارت المجاني التجريبي (Trial)', category: 'الهوت سبوت', description: 'السماح بتجربة 5 دقائق للعملاء الجدد تلقائياً.', implemented: false),
  UpgradeIdea(number: 37, title: 'التحكم في أقصى عدد أجهزة لنفس الكارت', category: 'الكروت', description: 'ضبط Shared Users (جهاز واحد أو جهازين).', implemented: false),
  UpgradeIdea(number: 38, title: 'إدارة أكثر من سيرفر مايكروتيك في نفس التطبيق', category: 'الإدارة', description: 'التبديل السريع بين الفروع أو نقاط التوزيع.', implemented: false),
  UpgradeIdea(number: 39, title: 'النسخ الاحتياطي التلقائي backup + rsc يومياً', category: 'الإدارة', description: 'سحب وحفظ نسخة إعدادات السيرفر على الموبايل.', implemented: false),
  UpgradeIdea(number: 40, title: 'فاحص ping و traceroute من جوه السيرفر', category: 'التشخيص', description: 'اختبار أي موقع أو IP مباشرة من واجهة RouterOS.', implemented: false),
  UpgradeIdea(number: 41, title: 'سجل الأخطاء و Log Live ملون ومفلتر', category: 'التشخيص', description: 'عرض محاولات الدخول الخاطئة وفصل الخطوط.', implemented: false),
  UpgradeIdea(number: 42, title: 'حماية السيرفر وتغيير بورتات SSH/WinBox', category: 'الأمان', description: 'تأمين RouterOS وغلق الخدمات غير المستخدمة.', implemented: false),
  UpgradeIdea(number: 43, title: 'مراقبة نقاط التوزيع AP المتصلة بالسيرفر', category: 'الشبكة', description: 'التأكد إن كل أكسس بوينت شغال via Netwatch.', implemented: false),
  UpgradeIdea(number: 44, title: 'إرسال رسالة تنبيه للعملاء عند انتهاء الباقة', category: 'المبيعات', description: 'تكامل واتساب سريع مع رقم العميل المسجل.', implemented: false),
  UpgradeIdea(number: 45, title: 'ربط كاميرات المراقبة عبر Bypassed IP', category: 'الأمان', description: 'استثناء الكاميرات والرسيفرات من صفحة الدخول.', implemented: false),
  UpgradeIdea(number: 46, title: 'دعم User Manager v7 المتكامل', category: 'الكروت', description: 'إدارة الباقات والمدفوعات للعملاء الدائمين.', implemented: false),
  UpgradeIdea(number: 47, title: 'تصدير بيانات الكروت إلى Excel / CSV', category: 'المبيعات', description: 'مشاركة الدفعة مع المحاسب أو الموزعين بسهولة.', implemented: false),
  UpgradeIdea(number: 48, title: 'جدول إعادة تشغيل أوتوماتيكي أسبوعي للسيرفر', category: 'الأتمتة', description: 'الحفاظ على أداء الرام وتحديث الجلسات العالقة.', implemented: false),
  UpgradeIdea(number: 49, title: 'صلاحيات متعددة (مدير / موزع / فني)', category: 'الإدارة', description: 'كل موزع يرى دفعاته فقط بدون الوصول للإعدادات.', implemented: false),
  UpgradeIdea(number: 50, title: 'ربط بعيد آمن عبر WireGuard / ZeroTier', category: 'الاتصال', description: 'التحكم في المايكروتيك وكروتك من خارج الشبكة.', implemented: false),
];
