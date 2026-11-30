import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';

class SpeedQosTab extends StatefulWidget {
  final VoidCallback onOpenRouterForQos;
  const SpeedQosTab({super.key, required this.onOpenRouterForQos});

  @override
  State<SpeedQosTab> createState() => _SpeedQosTabState();
}

class _SpeedQosTabState extends State<SpeedQosTab> {
  bool _testing = false;
  double _downloadMbps = 0;
  int _pingMs = 0;
  String _status = 'اضغط "قياس السرعة الآن" لاختبار سرعة الخط الفعلية';

  double _totalLineMbps = 30;
  int _usersCount = 5;

  Future<void> _runSpeedTest() async {
    if (_testing) return;
    setState(() {
      _testing = true;
      _downloadMbps = 0;
      _pingMs = 0;
      _status = 'جاري قياس زمن الاستجابة (Ping)...';
    });

    try {
      final swPing = Stopwatch()..start();
      final sock = await Socket.connect('1.1.1.1', 443, timeout: const Duration(seconds: 4));
      swPing.stop();
      await sock.close();
      final ping = swPing.elapsedMilliseconds;

      if (mounted) {
        setState(() {
          _pingMs = ping;
          _status = 'جاري قياس سرعة التحميل الفعلية...';
        });
      }

      // Download ~3 MB test payload via Cloudflare speed endpoint
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 8);
      final req = await client.getUrl(Uri.parse('https://speed.cloudflare.com/__down?bytes=3000000'));
      final swDown = Stopwatch()..start();
      final resp = await req.close();
      int totalBytes = 0;
      await for (final chunk in resp) {
        totalBytes += chunk.length;
        final secs = swDown.elapsedMilliseconds / 1000.0;
        if (secs > 0.2 && mounted) {
          final mbps = (totalBytes * 8) / (secs * 1000000);
          setState(() => _downloadMbps = mbps);
        }
      }
      swDown.stop();
      client.close();

      final secs = (swDown.elapsedMilliseconds / 1000.0).clamp(0.1, 60.0);
      final finalMbps = (totalBytes * 8) / (secs * 1000000);

      if (mounted) {
        setState(() {
          _downloadMbps = finalMbps;
          _status = 'تم الاختبار بنجاح (${(totalBytes / (1024 * 1024)).toStringAsFixed(1)} MB)';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'تأكد أن الواي فاي متصل بالإنترنت لقياس السرعة ($e)';
        });
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final perUserMbps = _totalLineMbps / _usersCount;
    final perUserKbps = (perUserMbps * 1024).round();
    final hourlyGbPerUser = (perUserMbps * 3600 / 8 / 1024).toStringAsFixed(2);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('قياس سرعة الإنترنت الفعلية', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _metricBox('التحميل', '${_downloadMbps.toStringAsFixed(1)} Mbps', Icons.download, Colors.blue),
                    _metricBox('البينج (Ping)', '$_pingMs ms', Icons.speed, Colors.green),
                  ],
                ),
                const SizedBox(height: 12),
                Text(_status, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _testing ? null : _runSpeedTest,
                    icon: _testing
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.play_arrow),
                    label: Text(_testing ? 'جاري القياس...' : 'قياس السرعة الآن'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1565C0),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('حاسبة تحديد وتقسيم السرعة (QoS)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('إجمالي سرعة الخط: ${_totalLineMbps.round()} ميجا'),
                Slider(
                  value: _totalLineMbps,
                  min: 5,
                  max: 100,
                  divisions: 19,
                  label: '${_totalLineMbps.round()} Mbps',
                  onChanged: (v) => setState(() => _totalLineMbps = v),
                ),
                Text('عدد الأجهزة / المستخدمين: $_usersCount'),
                Slider(
                  value: _usersCount.toDouble(),
                  min: 1,
                  max: 25,
                  divisions: 24,
                  label: '$_usersCount أجهزة',
                  onChanged: (v) => setState(() => _usersCount = v.round()),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('الحد المقترح لكل جهاز: ${perUserMbps.toStringAsFixed(1)} Mbps ($perUserKbps Kbps)',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('أقصى استهلاك نظري في الساعة لكل جهاز: ~$hourlyGbPerUser GB',
                          style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('خطوات تحديد السرعة داخل الراوترات الشائعة:', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  '• راوترات WE / ZTE H108N: ادخل على Network ⬅ WLAN ⬅ Basic ثم غيّر Mode إلى 802.11b أو 802.11g لتخفيض السرعة، أو قلل Transmitting Power للحفاظ على الباقة.\n'
                  '• راوترات WE الحديثة (H168N / HG630): ادخل على Internet ⬅ QoS / Bandwidth Control وضع القيمة بالكيلوبت ($perUserKbps Kbps) لكل جهاز أو IP.\n'
                  '• راوترات TP-Link: ادخل على Bandwidth Control وحدد Min / Max لكل IP.',
                  style: const TextStyle(fontSize: 13, height: 1.5),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: widget.onOpenRouterForQos,
                    icon: const Icon(Icons.tune),
                    label: const Text('فتح صفحة الراوتر لتطبيق تحديد السرعة'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _metricBox(String label, String value, IconData icon, Color color) {
    return Container(
      width: 145,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        ],
      ),
    );
  }
}
