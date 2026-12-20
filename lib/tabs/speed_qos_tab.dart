import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/router_models.dart';
import '../services/native_bridge.dart';

class SpeedQosTab extends StatefulWidget {
  final VoidCallback onOpenRouterForQos;
  const SpeedQosTab({super.key, required this.onOpenRouterForQos});

  @override
  State<SpeedQosTab> createState() => _SpeedQosTabState();
}

class _SpeedQosTabState extends State<SpeedQosTab> {
  bool _testingNow = false;
  bool _scheduleActive = false;
  double _liveMbps = 0;
  double _lastDownloadMbps = 0;
  double _lastUploadMbps = 0;
  int _livePing = 0;
  String _phase = 'جاهز للقياس';
  String _status = 'اضغط «ابدأ القياس» لمعرفة سرعتك الحقيقية';

  String _intervalMode = '60';
  int _targetCount = 5;
  int _remainingCount = 0;
  int _countdownSec = 0;
  Timer? _countdownTimer;

  final List<SpeedTestRecord> _records = [];

  double _totalLineMbps = 40;
  int _usersCount = 4;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  /// Measures TCP connect latency using 3 samples and returns the median (ms).
  Future<int> _measureAccuratePing() async {
    final samples = <int>[];
    for (int i = 0; i < 3; i++) {
      try {
        final sw = Stopwatch()..start();
        final s = await Socket.connect('1.1.1.1', 443, timeout: const Duration(seconds: 3));
        sw.stop();
        await s.close();
        samples.add(sw.elapsedMilliseconds);
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
    if (samples.isEmpty) return 0;
    samples.sort();
    return samples[samples.length ~/ 2];
  }

  /// Measures real download speed using 4 parallel streams, ignoring TTFB and
  /// TCP slow-start warmup so results closely match Fast.com / Speedtest.
  Future<double> _measureAccurateDownload() async {
    const int streams = 4;
    const int bytesPerStream = 10 * 1000 * 1000; // 10 MB per stream
    const int maxDurationMs = 5500;
    const int warmupMs = 500;

    final clients = <HttpClient>[];
    final swTotal = Stopwatch();
    int totalBytes = 0;
    int warmupBytes = 0;
    bool warmupCaptured = false;
    bool stopRequested = false;

    final uiTimer = Timer.periodic(const Duration(milliseconds: 160), (_) {
      if (!swTotal.isRunning || !mounted) return;
      final elapsedMs = swTotal.elapsedMilliseconds;
      if (elapsedMs >= maxDurationMs) {
        stopRequested = true;
      }
      if (elapsedMs > warmupMs && warmupCaptured) {
        final measuredBytes = totalBytes - warmupBytes;
        final measuredSec = (elapsedMs - warmupMs) / 1000.0;
        if (measuredSec > 0.15) {
          final speed = (measuredBytes * 8) / (measuredSec * 1000000.0);
          setState(() => _liveMbps = speed);
        }
      } else if (elapsedMs > 200) {
        final speed = (totalBytes * 8) / ((elapsedMs / 1000.0) * 1000000.0);
        setState(() => _liveMbps = speed);
      }
    });

    try {
      Future<void> runStream(int id) async {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 6)
          ..idleTimeout = const Duration(seconds: 5);
        clients.add(client);
        try {
          final url = 'https://speed.cloudflare.com/__down?bytes=$bytesPerStream&r=${DateTime.now().microsecondsSinceEpoch}_$id';
          final req = await client.getUrl(Uri.parse(url));
          req.headers.set('Cache-Control', 'no-cache');
          final resp = await req.close();
          if (resp.statusCode != 200) return;

          await for (final chunk in resp) {
            if (stopRequested) break;
            if (!swTotal.isRunning) {
              // Start timer ONLY on first actual payload byte (excludes DNS/TCP/TLS/TTFB!)
              swTotal.start();
            }
            totalBytes += chunk.length;
            final el = swTotal.elapsedMilliseconds;
            if (!warmupCaptured && el >= warmupMs) {
              warmupBytes = totalBytes;
              warmupCaptured = true;
            }
            if (el >= maxDurationMs) {
              stopRequested = true;
              break;
            }
          }
        } catch (_) {
        } finally {
          client.close(force: true);
        }
      }

      await Future.wait(List.generate(streams, runStream));
    } finally {
      uiTimer.cancel();
      for (final c in clients) {
        try {
          c.close(force: true);
        } catch (_) {}
      }
      swTotal.stop();
    }

    if (totalBytes <= 0 || swTotal.elapsedMilliseconds <= 0) return 0;

    if (warmupCaptured && swTotal.elapsedMilliseconds > warmupMs + 300) {
      final measuredBytes = totalBytes - warmupBytes;
      final measuredSec = (swTotal.elapsedMilliseconds - warmupMs) / 1000.0;
      if (measuredBytes > 0 && measuredSec > 0.1) {
        return (measuredBytes * 8) / (measuredSec * 1000000.0);
      }
    }
    return (totalBytes * 8) / ((swTotal.elapsedMilliseconds / 1000.0) * 1000000.0);
  }

  /// Measures approximate upload speed with a 1.5 MB POST to Cloudflare.
  Future<double> _measureAccurateUpload() async {
    const int uploadSize = 1500 * 1000;
    final payload = Uint8List(uploadSize);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.postUrl(Uri.parse('https://speed.cloudflare.com/__up'));
      req.headers.set('Content-Type', 'application/octet-stream');
      req.contentLength = uploadSize;
      final sw = Stopwatch()..start();
      const int chunkSize = 65536;
      for (int offset = 0; offset < uploadSize; offset += chunkSize) {
        final end = min(offset + chunkSize, uploadSize);
        req.add(payload.sublist(offset, end));
        await req.flush();
      }
      final resp = await req.close();
      await resp.drain<void>();
      sw.stop();
      final sec = (sw.elapsedMilliseconds / 1000.0).clamp(0.15, 60.0);
      return (uploadSize * 8) / (sec * 1000000.0);
    } catch (_) {
      return 0;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _measureOnce() async {
    if (_testingNow) return;
    setState(() {
      _testingNow = true;
      _liveMbps = 0;
      _livePing = 0;
      _phase = 'جاري قياس البينج...';
      _status = 'بنقيس زمن الاستجابة (3 قراءات)...';
    });

    int devicesCount = 1;
    try {
      final wifi = await NativeBridge.getWifiInfo();
      final devs = await NativeBridge.scanDevices(wifi.gateway, wifi.selfIp, {});
      devicesCount = devs.isNotEmpty ? devs.length : 1;
    } catch (_) {}

    final ping = await _measureAccuratePing();
    if (mounted) {
      setState(() {
        _livePing = ping;
        _phase = 'جاري قياس التحميل (4 مسارات)...';
        _status = 'بنقيس سرعة التحميل الحقيقية بدقة...';
      });
    }

    final downMbps = await _measureAccurateDownload();
    double upMbps = 0;
    if (downMbps > 0 && mounted) {
      setState(() {
        _lastDownloadMbps = downMbps;
        _liveMbps = downMbps;
        _phase = 'جاري قياس الرفع...';
        _status = 'التحميل ${downMbps.toStringAsFixed(1)} Mbps — بنقيس الرفع...';
      });
      upMbps = await _measureAccurateUpload();
    }

    final ok = downMbps > 0;
    final now = DateTime.now();
    final timeLabel =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

    if (mounted) {
      setState(() {
        _testingNow = false;
        _liveMbps = downMbps;
        _lastDownloadMbps = downMbps;
        _lastUploadMbps = upMbps;
        _livePing = ping;
        _phase = ok ? 'اكتمل القياس ✓' : 'تعذر الاتصال';
        _records.insert(
          0,
          SpeedTestRecord(
            timeLabel: timeLabel,
            connected: ok,
            downloadMbps: downMbps,
            pingMs: ping,
            connectedDevices: devicesCount,
          ),
        );
        _status = ok
            ? 'تحميل ${downMbps.toStringAsFixed(1)} • رفع ${upMbps.toStringAsFixed(1)} Mbps • بينج ${ping}ms'
            : 'تأكد من الاتصال بالإنترنت وحاول مرة أخرى';
      });
    }
  }

  void _startScheduledMonitor() {
    _stopSchedule();
    setState(() {
      _records.clear();
      _scheduleActive = true;
      _remainingCount = _targetCount;
    });
    _runNextScheduledStep();
  }

  Future<void> _runNextScheduledStep() async {
    if (!_scheduleActive || _remainingCount <= 0) {
      if (mounted) {
        setState(() {
          _scheduleActive = false;
          _countdownSec = 0;
          _status = 'اكتملت القياسات (${_records.length}) ✅';
        });
      }
      return;
    }

    _remainingCount--;
    await _measureOnce();

    if (!_scheduleActive || _remainingCount <= 0) {
      if (mounted) {
        setState(() {
          _scheduleActive = false;
          _countdownSec = 0;
          _status = 'اكتمل جدول القياس (${_records.length} مرات) ✅';
        });
      }
      return;
    }

    final int waitSec = _intervalMode == 'random'
        ? (20 + Random().nextInt(160))
        : (int.tryParse(_intervalMode) ?? 60);

    if (mounted) {
      setState(() {
        _countdownSec = waitSec;
        _status = 'القياس القادم خلال $_countdownSec ث (متبقي $_remainingCount)';
      });
    }

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || !_scheduleActive) {
        t.cancel();
        return;
      }
      if (_countdownSec <= 1) {
        t.cancel();
        _runNextScheduledStep();
      } else {
        setState(() {
          _countdownSec--;
          _status = 'القياس القادم خلال $_countdownSec ث (متبقي $_remainingCount)';
        });
      }
    });
  }

  void _stopSchedule() {
    _countdownTimer?.cancel();
    if (mounted) {
      setState(() {
        _scheduleActive = false;
        _remainingCount = 0;
        _countdownSec = 0;
      });
    }
  }

  String _quickVerdict() {
    if (_records.isEmpty) return 'اضغط «ابدأ القياس» لمعرفة حالة سرعتك الحقيقية.';
    final r = _records.first;
    if (!r.connected) return 'الإنترنت مفصول حالياً — راجع لمبة DSL/Internet.';
    if (r.downloadMbps >= 30) return 'سرعتك ممتازة جداً ومستقرة (${r.downloadMbps.toStringAsFixed(1)} Mbps).';
    if (r.downloadMbps >= 15) return 'سرعتك جيدة (${r.downloadMbps.toStringAsFixed(1)} Mbps).';
    if (r.connectedDevices >= 5) {
      return 'السرعة قليلة (${r.downloadMbps.toStringAsFixed(1)} Mbps) وبسبب ضغط ${r.connectedDevices} أجهزة.';
    }
    return 'السرعة ضعيفة (${r.downloadMbps.toStringAsFixed(1)} Mbps) رغم قلة الأجهزة — راجع الخط أو الدعم.';
  }

  @override
  Widget build(BuildContext context) {
    final perUserMbps = _usersCount > 0 ? (_totalLineMbps / _usersCount) : _totalLineMbps;
    final perUserKbps = (perUserMbps * 1024).round();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Big clean Speedometer card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              Text(
                _phase,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: _testingNow ? const Color(0xFF0284C7) : const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _liveMbps.toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: 60,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  height: 1.0,
                ),
              ),
              const Text(
                'Mbps',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0284C7)),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _miniStat('تحميل', '${_lastDownloadMbps.toStringAsFixed(1)} M', const Color(0xFF0284C7), Icons.download),
                  _miniStat('رفع', '${_lastUploadMbps.toStringAsFixed(1)} M', const Color(0xFF10B981), Icons.upload),
                  _miniStat('بينج', _livePing > 0 ? '$_livePing ms' : '--', const Color(0xFFF59E0B), Icons.network_ping),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _testingNow ? null : _measureOnce,
                  icon: _testingNow
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Icon(Icons.speed, size: 22),
                  label: Text(
                    _testingNow ? 'جاري القياس...' : 'ابدأ القياس الآن',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _status,
                style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Clear one-line verdict
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F9FF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFBAE6FD)),
          ),
          child: Row(
            children: [
              const Icon(Icons.insights, color: Color(0xFF0284C7)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _quickVerdict(),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0C4A6E)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Recent results table
        if (_records.isNotEmpty) ...[
          const Text('آخر القياسات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 6),
          ..._records.take(6).map((r) => Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    r.connected ? Icons.check_circle : Icons.error,
                    color: r.connected ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                  ),
                  title: Text(
                    r.connected ? '${r.downloadMbps.toStringAsFixed(1)} Mbps' : 'منقطع',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text('الوقت: ${r.timeLabel} • متصلين: ${r.connectedDevices}'),
                  trailing: Text('${r.pingMs} ms', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                ),
              )),
          const SizedBox(height: 8),
        ],

        // Collapsible advanced tools (keeps screen clean!)
        ExpansionTile(
          title: const Text('جدولة قياس تلقائي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
          backgroundColor: Colors.white,
          collapsedBackgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
          collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _intervalMode,
                    decoration: const InputDecoration(labelText: 'الفاصل', isDense: true, border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: '30', child: Text('كل 30 ثانية')),
                      DropdownMenuItem(value: '60', child: Text('كل دقيقة')),
                      DropdownMenuItem(value: '300', child: Text('كل 5 دقائق')),
                      DropdownMenuItem(value: 'random', child: Text('عشوائي')),
                    ],
                    onChanged: _scheduleActive ? null : (v) => setState(() => _intervalMode = v ?? '60'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _targetCount,
                    decoration: const InputDecoration(labelText: 'العدد', isDense: true, border: OutlineInputBorder()),
                    items: const [3, 5, 10]
                        .map((n) => DropdownMenuItem(value: n, child: Text('$n مرات')))
                        .toList(),
                    onChanged: _scheduleActive ? null : (v) => setState(() => _targetCount = v ?? 5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _scheduleActive ? _stopSchedule : _startScheduledMonitor,
                icon: Icon(_scheduleActive ? Icons.stop : Icons.alarm),
                label: Text(_scheduleActive ? 'إيقاف الجدولة ($_countdownSec ث)' : 'تشغيل القياس التلقائي'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _scheduleActive ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ExpansionTile(
          title: const Text('حاسبة توزيع السرعة QoS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
          backgroundColor: Colors.white,
          collapsedBackgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
          collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          children: [
            Text('سرعة الباقة: ${_totalLineMbps.toInt()} Mbps', style: const TextStyle(fontSize: 12)),
            Slider(
              value: _totalLineMbps,
              min: 5,
              max: 100,
              divisions: 19,
              onChanged: (v) => setState(() => _totalLineMbps = v),
            ),
            Text('عدد المستخدمين: $_usersCount', style: const TextStyle(fontSize: 12)),
            Slider(
              value: _usersCount.toDouble(),
              min: 1,
              max: 20,
              divisions: 19,
              onChanged: (v) => setState(() => _usersCount = v.round()),
            ),
            Text(
              'نصيب كل جهاز: ${perUserMbps.toStringAsFixed(1)} Mbps ($perUserKbps kbps)',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0284C7)),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: widget.onOpenRouterForQos,
                icon: const Icon(Icons.router, size: 18),
                label: const Text('فتح صفحة QoS في الراوتر'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _miniStat(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        ],
      ),
    );
  }
}
