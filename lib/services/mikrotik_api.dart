import 'dart:convert';
import 'dart:io';
import '../models/router_models.dart';

/// Lightweight RouterOS v7+ REST API client (zero external dependencies).
/// Accepts self-signed HTTPS certificates on local MikroTik routers.
class MikrotikApi {
  final MikrotikConfig config;

  MikrotikApi(this.config);

  HttpClient _client() {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    c.badCertificateCallback = (cert, host, port) => true;
    return c;
  }

  String get _authHeader {
    final raw = '${config.username}:${config.password}';
    return 'Basic ${base64Encode(utf8.encode(raw))}';
  }

  Future<dynamic> _request(String method, String path, {Map<String, dynamic>? body}) async {
    final client = _client();
    try {
      final uri = Uri.parse('${config.baseUrl}/rest$path');
      final req = await client.openUrl(method, uri);
      req.headers.set('Authorization', _authHeader);
      req.headers.set('Accept', 'application/json');
      if (body != null) {
        req.headers.set('Content-Type', 'application/json');
        req.write(jsonEncode(body));
      }
      final resp = await req.close();
      final text = await utf8.decodeStream(resp);
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        if (text.trim().isEmpty) return null;
        return jsonDecode(text);
      }
      throw HttpException('RouterOS HTTP ${resp.statusCode}: $text');
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> getSystemResource() async {
    final data = await _request('GET', '/system/resource');
    if (data is Map) return Map<String, dynamic>.from(data);
    return {};
  }

  Future<String> getIdentity() async {
    final data = await _request('GET', '/system/identity');
    if (data is Map) return data['name']?.toString() ?? 'MikroTik';
    return 'MikroTik';
  }

  Future<List<Map<String, dynamic>>> getHotspotActive() async {
    final data = await _request('GET', '/ip/hotspot/active');
    if (data is List) return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return [];
  }

  Future<List<Map<String, dynamic>>> getDhcpLeases() async {
    final data = await _request('GET', '/ip/dhcp-server/lease');
    if (data is List) return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return [];
  }

  Future<List<Map<String, dynamic>>> getSimpleQueues() async {
    final data = await _request('GET', '/queue/simple');
    if (data is List) return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return [];
  }

  Future<void> removeHotspotActive(String id) async {
    await _request('DELETE', '/ip/hotspot/active/$id');
  }

  Future<void> addHotspotUser(MikrotikVoucher v) async {
    final body = <String, dynamic>{
      'name': v.code,
      'password': v.password,
      'profile': v.profile,
      if (v.timeLimit.isNotEmpty && v.timeLimit != 'غير محدود') 'limit-uptime': v.timeLimit,
      if (v.dataLimit.isNotEmpty && v.dataLimit != 'غير محدود') 'limit-bytes-total': v.dataLimit,
      if (v.batchName.isNotEmpty) 'comment': '${v.batchName} | ${v.price.toStringAsFixed(0)}EGP',
    };
    await _request('PUT', '/ip/hotspot/user', body: body);
  }

  Future<void> addSimpleQueue({
    required String name,
    required String targetIp,
    required String maxLimit, // e.g. '2M/5M'
  }) async {
    await _request('PUT', '/queue/simple', body: {
      'name': name,
      'target': targetIp,
      'max-limit': maxLimit,
    });
  }

  Future<void> reboot() async {
    await _request('POST', '/system/reboot', body: {});
  }
}
