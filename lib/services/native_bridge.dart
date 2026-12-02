import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import '../models/router_models.dart';

class AppVersionUrls {
  static const String githubRepo = 'zpzz300-rgb/router-opener';
  static const String repoUrl = 'https://github.com/$githubRepo';
  static const String releasesUrl = '$repoUrl/releases/latest';
  static const String browserDownloadPageUrl = 'https://zpzz300-rgb.github.io/router-opener/';
  static const String apiLatestUrl = 'https://api.github.com/repos/$githubRepo/releases/latest';
  static const String versionJsonUrl = 'https://raw.githubusercontent.com/$githubRepo/main/version.json';
}

class RemoteUpdateInfo {
  final String versionName;
  final int updateNumber;
  final String apkUrl;
  final String releaseUrl;
  final String notes;

  RemoteUpdateInfo({
    required this.versionName,
    required this.updateNumber,
    required this.apkUrl,
    required this.releaseUrl,
    required this.notes,
  });
}

class UpdateProgressEvent {
  final int percent;
  final String status;
  final String filePath;
  final String error;

  UpdateProgressEvent({
    required this.percent,
    required this.status,
    required this.filePath,
    required this.error,
  });
}

class WifiStatusInfo {
  final String gateway;
  final String selfIp;
  final String ssid;
  final int rssi;
  final int linkSpeedMbps;
  final int frequencyMhz;
  final String connType;

  WifiStatusInfo({
    required this.gateway,
    required this.selfIp,
    required this.ssid,
    required this.rssi,
    required this.linkSpeedMbps,
    required this.frequencyMhz,
    this.connType = 'Wi-Fi',
  });
}

class UsbOtgDevice {
  final String deviceName;
  final String vendorId;
  final String productId;
  final String manufacturer;
  final String product;
  final String vendorGuess;
  final bool hasPermission;
  final bool hasSerial;
  final bool hasEthernet;

  UsbOtgDevice({
    required this.deviceName,
    required this.vendorId,
    required this.productId,
    required this.manufacturer,
    required this.product,
    required this.vendorGuess,
    required this.hasPermission,
    required this.hasSerial,
    required this.hasEthernet,
  });
}

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.aboomar.router_opener/native');
  static const EventChannel _progressChannel = EventChannel('com.aboomar.router_opener/update_progress');

  static Stream<UpdateProgressEvent> get updateProgressStream {
    if (Platform.isWindows) {
      return const Stream<UpdateProgressEvent>.empty();
    }
    return _progressChannel.receiveBroadcastStream().map((raw) {
      final m = Map<String, dynamic>.from(raw as Map);
      return UpdateProgressEvent(
        percent: (m['percent'] as num?)?.toInt() ?? 0,
        status: m['status']?.toString() ?? '',
        filePath: m['filePath']?.toString() ?? '',
        error: m['error']?.toString() ?? '',
      );
    });
  }

  static Future<void> _ensureWindowsProxy() async {
    try {
      final s = await Socket.connect('127.0.0.1', 8888, timeout: const Duration(milliseconds: 350));
      await s.close();
      return;
    } catch (_) {}

    const proxyPath = r'D:\RouterAccess\router_proxy.py';
    if (File(proxyPath).existsSync()) {
      await Process.start('pythonw', [proxyPath], mode: ProcessStartMode.detached);
      for (int i = 0; i < 15; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        try {
          final s = await Socket.connect('127.0.0.1', 8888, timeout: const Duration(milliseconds: 250));
          await s.close();
          return;
        } catch (_) {}
      }
    }
  }

  static Future<String> startProxy(String host) async {
    if (Platform.isWindows) {
      await _ensureWindowsProxy();
      try {
        final client = HttpClient();
        final req = await client.getUrl(Uri.parse('http://127.0.0.1:8888/__api/set_target?host=${Uri.encodeComponent(host)}'));
        await req.close();
        client.close();
      } catch (_) {}
      return 'http://127.0.0.1:8888/';
    }
    final res = await _channel.invokeMethod('startProxy', {'host': host});
    final m = Map<String, dynamic>.from(res as Map);
    return m['url']?.toString() ?? 'http://127.0.0.1:8888/';
  }

  static Future<WifiStatusInfo> getWifiInfo() async {
    if (Platform.isWindows) {
      String gw = '192.168.1.1';
      String selfIp = '';
      String ssid = 'شبكة الكمبيوتر';
      String connType = 'Windows';
      try {
        final ipRes = await Process.run('ipconfig', []);
        final lines = ipRes.stdout.toString().split('\n');
        for (final line in lines) {
          if (line.contains('IPv4 Address') && selfIp.isEmpty) {
            final m = RegExp(r'(\d+\.\d+\.\d+\.\d+)').firstMatch(line);
            if (m != null) selfIp = m.group(1)!;
          }
          if (line.contains('Default Gateway')) {
            final m = RegExp(r'(\d+\.\d+\.\d+\.\d+)').firstMatch(line);
            if (m != null) gw = m.group(1)!;
          }
        }
        final wlanRes = await Process.run('netsh', ['wlan', 'show', 'interfaces']);
        final wOut = wlanRes.stdout.toString();
        final sMatch = RegExp(r'^\s*SSID\s*:\s*(.+)$', multiLine: true).firstMatch(wOut);
        if (sMatch != null) {
          ssid = sMatch.group(1)!.trim();
          connType = 'Wi-Fi (Windows)';
        }
      } catch (_) {}
      return WifiStatusInfo(
        gateway: gw,
        selfIp: selfIp,
        ssid: ssid,
        rssi: -50,
        linkSpeedMbps: 144,
        frequencyMhz: 2400,
        connType: connType,
      );
    }
    final res = await _channel.invokeMethod('getWifiInfo');
    final m = Map<String, dynamic>.from(res as Map);
    return WifiStatusInfo(
      gateway: m['gateway']?.toString() ?? '192.168.1.1',
      selfIp: m['selfIp']?.toString() ?? '',
      ssid: m['ssid']?.toString() ?? 'Wi-Fi',
      rssi: (m['rssi'] as num?)?.toInt() ?? 0,
      linkSpeedMbps: (m['linkSpeed'] as num?)?.toInt() ?? 0,
      frequencyMhz: (m['frequency'] as num?)?.toInt() ?? 0,
      connType: m['connType']?.toString() ?? 'Wi-Fi',
    );
  }

  static Future<List<NetworkDevice>> scanDevices(
    String gateway,
    String selfIp,
    Map<String, String> nicknames,
  ) async {
    if (Platform.isWindows) {
      final list = <NetworkDevice>[];
      try {
        final arp = await Process.run('arp', ['-a']);
        for (final line in arp.stdout.toString().split('\n')) {
          final m = RegExp(r'(\d+\.\d+\.\d+\.\d+)\s+([0-9a-fA-F-]{17})\s+(\w+)').firstMatch(line);
          if (m != null) {
            final ip = m.group(1)!;
            final mac = m.group(2)!.replaceAll('-', ':').toUpperCase();
            if (!ip.endsWith('.255') && !ip.startsWith('224.') && !ip.startsWith('239.') && mac != 'FF:FF:FF:FF:FF:FF') {
              list.add(NetworkDevice(
                ip: ip,
                mac: mac,
                hostname: '',
                latencyMs: 2,
                isGateway: ip == gateway,
                isSelf: ip == selfIp,
                customName: nicknames[mac] ?? nicknames[ip] ?? '',
              ));
            }
          }
        }
      } catch (_) {}
      return list;
    }
    final res = await _channel.invokeMethod('scanDevices', {
      'gateway': gateway,
      'selfIp': selfIp,
    });
    final list = (res as List?) ?? [];
    return list.map((item) {
      final m = Map<String, dynamic>.from(item as Map);
      final ip = m['ip']?.toString() ?? '';
      final mac = m['mac']?.toString() ?? '';
      final key = mac.isNotEmpty ? mac : ip;
      return NetworkDevice(
        ip: ip,
        mac: mac,
        hostname: m['hostname']?.toString() ?? '',
        latencyMs: (m['latencyMs'] as num?)?.toInt() ?? 1,
        isGateway: m['isGateway'] == true,
        isSelf: m['isSelf'] == true,
        customName: nicknames[key] ?? nicknames[ip] ?? '',
      );
    }).toList();
  }

  static Future<List<UsbOtgDevice>> listUsbOtg() async {
    if (Platform.isWindows) return [];
    final res = await _channel.invokeMethod('listUsbOtg');
    final list = (res as List?) ?? [];
    return list.map((item) {
      final m = Map<String, dynamic>.from(item as Map);
      return UsbOtgDevice(
        deviceName: m['deviceName']?.toString() ?? '',
        vendorId: m['vendorId']?.toString() ?? '',
        productId: m['productId']?.toString() ?? '',
        manufacturer: m['manufacturer']?.toString() ?? '',
        product: m['product']?.toString() ?? '',
        vendorGuess: m['vendorGuess']?.toString() ?? '',
        hasPermission: m['hasPermission'] == true,
        hasSerial: m['hasSerial'] == true,
        hasEthernet: m['hasEthernet'] == true,
      );
    }).toList();
  }

  static Future<bool> requestUsbPermission(String deviceName) async {
    if (Platform.isWindows) return false;
    final res = await _channel.invokeMethod('requestUsbPermission', {'deviceName': deviceName});
    return res == true;
  }

  static Future<String> sendUsbAtCommand(String deviceName, String command) async {
    if (Platform.isWindows) return 'متاح عبر Android OTG فقط';
    final res = await _channel.invokeMethod('sendUsbAtCommand', {'deviceName': deviceName, 'command': command});
    return res?.toString() ?? '';
  }

  static Future<Map<String, dynamic>> inspectRouterDeep(String host) async {
    if (Platform.isWindows) {
      await _ensureWindowsProxy();
      try {
        final client = HttpClient();
        final req = await client.getUrl(Uri.parse('http://127.0.0.1:8888/__api/probe?host=${Uri.encodeComponent(host)}'));
        final resp = await req.close();
        final txt = await utf8.decodeStream(resp);
        client.close();
        final j = jsonDecode(txt) as Map<String, dynamic>;
        return {
          'host': host,
          'reachable': j['reachable_http'] == true || j['reachable_https'] == true,
          'protocol': j['reachable_https'] == true ? 'HTTPS' : (j['reachable_http'] == true ? 'HTTP' : ''),
          'brand': j['brand_guess'] ?? 'غير محدد',
          'server': j['server'] ?? '',
          'title': j['title'] ?? '',
          'model': (j['huawei_info'] is Map) ? (j['huawei_info']['DeviceName'] ?? '') : (j['title'] ?? ''),
          'softwareVersion': (j['huawei_info'] is Map) ? (j['huawei_info']['SoftwareVersion'] ?? '') : '',
          'hardwareVersion': (j['huawei_info'] is Map) ? (j['huawei_info']['HardwareVersion'] ?? '') : '',
        };
      } catch (_) {
        return {'host': host, 'reachable': false, 'brand': 'غير متصل'};
      }
    }
    final res = await _channel.invokeMethod('inspectRouterDeep', {'host': host});
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<String> httpGetViaInternet(String url) async {
    if (Platform.isWindows) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'RouterOpener-Windows/3.0');
      final resp = await req.close();
      final body = await utf8.decodeStream(resp);
      client.close();
      return body;
    }
    final res = await _channel.invokeMethod('httpGetViaInternet', {'url': url});
    return res?.toString() ?? '';
  }

  static Future<void> downloadUpdate(String url, String fileName) async {
    if (Platform.isWindows) return;
    await _channel.invokeMethod('downloadUpdate', {'url': url, 'fileName': fileName});
  }

  static Future<bool> installApk(String filePath) async {
    if (Platform.isWindows) return false;
    final res = await _channel.invokeMethod('installApk', {'filePath': filePath});
    return res == true;
  }

  static Future<Map<String, dynamic>> getAppInfo() async {
    if (Platform.isWindows) {
      return {'packageName': 'com.aboomar.routeropener', 'versionName': '3.0.0', 'versionCode': 3};
    }
    final res = await _channel.invokeMethod('getAppInfo');
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<void> shareText(String text) async {
    if (Platform.isWindows) {
      await Clipboard.setData(ClipboardData(text: text));
      return;
    }
    await _channel.invokeMethod('shareText', {'text': text});
  }

  static Future<void> openUrl(String url) async {
    if (Platform.isWindows) {
      await Process.start('cmd', ['/c', 'start', '', url]);
      return;
    }
    await _channel.invokeMethod('openUrl', {'url': url});
  }

  static Future<RemoteUpdateInfo?> fetchLatestRelease({required bool isTradersEdition}) async {
    try {
      final raw = await httpGetViaInternet(AppVersionUrls.apiLatestUrl);
      final obj = jsonDecode(raw) as Map<String, dynamic>;
      final tag = (obj['tag_name']?.toString() ?? '').trim();
      final body = obj['body']?.toString() ?? '';
      final htmlUrl = obj['html_url']?.toString() ?? AppVersionUrls.releasesUrl;
      final assets = (obj['assets'] as List?) ?? [];

      String matchedUrl = '';
      String fallbackApkUrl = '';

      for (final a in assets) {
        final am = Map<String, dynamic>.from(a as Map);
        final name = (am['name']?.toString() ?? '').toLowerCase();
        final url = am['browser_download_url']?.toString() ?? '';
        if (!name.endsWith('.apk')) continue;
        if (fallbackApkUrl.isEmpty) fallbackApkUrl = url;
        if (isTradersEdition && name.contains('traders')) {
          matchedUrl = url;
          break;
        }
        if (!isTradersEdition && !name.contains('traders')) {
          matchedUrl = url;
          break;
        }
      }

      final finalUrl = matchedUrl.isNotEmpty ? matchedUrl : fallbackApkUrl;
      if (tag.isNotEmpty && finalUrl.isNotEmpty) {
        final cleanVer = (tag.startsWith('v') || tag.startsWith('V')) ? tag.substring(1) : tag;
        final buildNum = _parseBuildNumber(cleanVer, body);
        return RemoteUpdateInfo(
          versionName: cleanVer,
          updateNumber: buildNum,
          apkUrl: finalUrl,
          releaseUrl: htmlUrl,
          notes: body,
        );
      }
    } catch (_) {
    }

    try {
      final raw = await httpGetViaInternet(AppVersionUrls.versionJsonUrl);
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final verName = j['versionName']?.toString() ?? '3.0.0';
      final verCode = (j['versionCode'] as num?)?.toInt() ?? 3;
      final url = isTradersEdition
          ? (j['tradersApkUrl']?.toString() ?? j['apkUrl']?.toString() ?? '')
          : (j['apkUrl']?.toString() ?? '');
      if (url.isEmpty) return null;
      return RemoteUpdateInfo(
        versionName: verName,
        updateNumber: verCode,
        apkUrl: url,
        releaseUrl: j['releaseUrl']?.toString() ?? AppVersionUrls.releasesUrl,
        notes: j['notes']?.toString() ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  static bool isVersionNewer({
    required String remoteVer,
    required int remoteBuild,
    required String localVer,
    required int localBuild,
  }) {
    final rInt = _semverToInt(remoteVer);
    final lInt = _semverToInt(localVer);
    if (rInt > lInt) return true;
    if (rInt == lInt && remoteBuild > localBuild) return true;
    return false;
  }

  static int _semverToInt(String v) {
    final clean = v.replaceAll(RegExp(r'[^0-9.]'), '');
    final parts = clean.split('.');
    int p0 = parts.isNotEmpty && parts[0].isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    int p1 = parts.length > 1 && parts[1].isNotEmpty ? int.tryParse(parts[1]) ?? 0 : 0;
    int p2 = parts.length > 2 && parts[2].isNotEmpty ? int.tryParse(parts[2]) ?? 0 : 0;
    return p0 * 10000 + p1 * 100 + p2;
  }

  static int _parseBuildNumber(String cleanVer, String body) {
    for (final line in body.split('\n')) {
      final l = line.trim().toLowerCase();
      if (l.startsWith('build:') || l.startsWith('update:') || l.startsWith('versioncode:')) {
        final digits = l.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.isNotEmpty) {
          return int.tryParse(digits) ?? _semverToInt(cleanVer);
        }
      }
    }
    return _semverToInt(cleanVer);
  }
}
