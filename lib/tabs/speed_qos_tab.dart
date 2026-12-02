import 'dart:async';
import 'dart:io';
import 'dart:math';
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
  int _livePing = 0;
  String _status = 'جاهز — يمكنك القياس الفوري أو ضبط المنبه للقياس التلقائي';

  String _intervalMode = '60'; // '30', '60', '300', 'random'
  int _targetCount = 5;
  int _remainingCount = 0;
  int _countdownSec = 0;
  Timer? _countdownTimer;

  final List<SpeedTestRecord> _records = [];

  double _totalLineMbps = 30;
  int _usersCount = 5;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _measureOnce() async {
    if (_testingNow) return;
    setState(() {
      _testingNow = true;
      _liveMbps = 0;
      _livePing = 0;
      _status = 'جاري فحص المتصلين بالشبكة وقياس السرعة...';
    });

    int devicesCount = 1;
    try {
      final wifi = await NativeBridge.getWifiInfo();
      final devs = await NativeBridge.scanDevices(wifi.gateway, wifi.selfIp, {});
      devicesCount = devs.isNotEmpty ? devs.length : 1;
    } catch (_) {}

    bool ok = false;
    int ping = 0;
    double mbps = 0;

    try {
      final swPing = Stopwatch()..start();
      final sock = await Socket.connect('1.1.1.1', 443, timeout: const Duration(seconds: 4));
      swPing.stop();
      await sock.close();
      ping = swPing.elapsedMilliseconds;

      if (mounted) setState(() => _livePing = ping);

      final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final req = await client.getUrl(Uri.parse('https://speed.cloudflare.com/__down?bytes=2500000'));
      final swDown = Stopwatch()..start();
      final resp = await req.close();
      int totalBytes = 0;
      await for (final chunk in resp) {
        totalBytes += chunk.length;
        final secs = swDown.elapsedMilliseconds / 1000.0;
        if (secs > 0.2 && mounted) {
          setState(() => _liveMbps = (totalBytes * 8) / (secs * 1000000));
        }
      }
      swDown.stop();
      client.close();
      final secs = (swDown.elapsedMilliseconds / 1000.0).clamp(0.1, 60.0);
      mbps = (totalBytes * 8) / (secs * 1000000);
      ok = true;
    } catch (_) {
      ok = false;
    }

    final now = DateTime.now();
    final timeLabel =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

    if (mounted) {
      setState(() {
        _testingNow = false;
        _liveMbps = mbps;
        _livePing = ping;
        _records.insert(
          0,
          SpeedTestRecord(
            timeLabel: timeLabel,
            connected: ok,
            downloadMbps: mbps,
            pingMs: ping,
            connectedDevices: devicesCount,
          ),
        );
        _status = ok
            ? 'القياس تم ($timeLabel): ${mbps.toStringAsFixed(1)} ميجا • متصلين: $devicesCount'
            : 'انقطاع أو ضعف شديد بالإنترنت ($timeLabel)';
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
          _status = 'اكتملت القياسات المجدولة (${_records.length}) — راجع الجدول والتحليل بالأسفل ✅';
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
        ? (20 + Random().nextInt(220))
        : (int.tryParse(_intervalMode) ?? 60);

    if (mounted) {
      setState(() {
        _countdownSec = waitSec;
        _status = 'القياس القادم خلال $_countdownSec ثانية (متبقي $_remainingCount)...';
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
          _status = 'القياس القادم خلال $_countdownSec ثانية (متبقي $_remainingCount)...';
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

  _SmartVerdict _buildSmartVerdict() {
    if (_records.isEmpty) {
      return _SmartVerdict(
        title: 'بانتظار القياس',
        body: 'اضغط "قياس الآن" أو شغل المنبه 5 مرات ليظهر لك التحليل الذكي للسبب.',
        bg: const Color(0xFFF1F5F9),
        border: const Color(0xFFCBD5E1),
        text: const Color(0xFF334155),
      );
    }

    final connectedRuns = _records.where((r) => r.connected).toList();
    if (connectedRuns.isEmpty) {
      return _SmartVerdict(
        title: 'الإنترنت مفصول تماماً!',
        body: 'جميع المحاولات فشلت في الوصول للإنترنت — راجع لمبة DSL/Internet في الراوتر أو تواصل مع خدمة العملاء.',
        bg: const Color(0xFFFEF2F2),
        border: const Color(0xFFFECACA),
        text: const Color(0xFF991B1B),
      );
    }

    final avgMbps = connectedRuns.map((e) => e.downloadMbps).reduce((a, b) => a + b) / connectedRuns.length;
    final avgPing = (connectedRuns.map((e) => e.pingMs).reduce((a, b) => a + b) / connectedRuns.length).round();
    final maxDevices = _records.map((e) => e.connectedDevices).reduce(max);
    final disconnects = _records.length - connectedRuns.length;

    if (disconnects > 0) {
      return _SmartVerdict(
        title: 'تقطيع متكرر في الاتصال ($disconnects من ${_records.length} مرات)',
        body: 'النت بيفصل ويجي (المتوسط ${avgMbps.toStringAsFixed(1)} ميجا). السبب غالباً مشكلة في سلك التليفون الأرضي (لحام/سبليتر) أو ضعف إشارة الراوتر — اطلب فني من الشركة لمراجعة الخط.',
        bg: const Color(0xFFFFFBEB),
        border: const Color(0xFFFDE68A),
        text: const Color(0xFF92400E),
      );
    }

    if (avgMbps < 8.0 && maxDevices >= 5) {
      return _SmartVerdict(
        title: 'السبب: ضغط المتصلين على الشبكة ($maxDevices أجهزة)',
        body: 'متوسط السرعة منخفض (${avgMbps.toStringAsFixed(1)} ميجا)، لكن عندك $maxDevices أجهزة شغالة على الواي فاي في نفس الوقت! السبب زحمة الاستهلاك على الراوتر — ادخل تبويب "المتصلين" واحظر الغرباء أو قلل السرعة العامة.',
        bg: const Color(0xFFFFFBEB),
        border: const Color(0xFFFDE68A),
        text: const Color(0xFF92400E),
      );
    }

    if (avgMbps < 8.0 && maxDevices <= 3) {
      return _SmartVerdict(
        title: 'السبب: ضعف سرعة الخط أو تقييد من الشركة!',
        body: 'الشبكة عليها $maxDevices أجهزة فقط ومع ذلك السرعة ضعيفة (${avgMbps.toStringAsFixed(1)} ميجا، بينج ${avgPing}ms). مفيش ضغط متصلين؛ أنصحك تكلم خدمة العملاء لرفع السرعة ومراجعة جودة الخط (SNR).',
        bg: const Color(0xFFFEF2F2),
        border: const Color(0xFFFECACA),
        text: const Color(0xFF991B1B),
      );
    }

    if (avgPing > 90) {
      return _SmartVerdict(
        title: 'السرعة جيدة (${avgMbps.toStringAsFixed(1)} ميجا) لكن البينج عالي (${avgPing}ms)',
        body: 'أداء التصفح والفيديو جيد، لكن استجابة الألعاب بطيئة. جرّب تغيير قناة الواي فاي أو تقليل تحميل الخلفية.',
        bg: const Color(0xFFEFF6FF),
        border: const Color(0xFFBFDBFE),
        text: const Color(0xFF1E40AF),
      );
    }

    return _SmartVerdict(
      title: 'الإنترنت ممتاز ومستقر ✅',
      body: 'متوسط السرعة ${avgMbps.toStringAsFixed(1)} Mbps والبينج ${avgPing}ms مع $maxDevices أجهزة على الشبكة — الخط شغال بكفاءة ولا تحتاج لرفع السرعة حالياً.',
      bg: const Color(0xFFECFDF5),
      border: const Color(0xFFA7F3D0),
      text: const Color(0xFF065F46),
    );
  }

  @override
  Widget build(BuildContext context) {
    final verdict = _buildSmartVerdict();
    final perUserMbps = _totalLineMbps / _usersCount;
    final perUserKbps = (perUserMbps * 1024).round();
    final hourlyGb = (perUserMbps * 3600 / 8 / 1024).toStringAsFixed(2);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('⚡ قياس السرعة والمنبه التلقائي الذكي',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _metricCard('السرعة الحالية', '${_liveMbps.toStringAsFixed(1)} Mbps', Icons.download, const Color(0xFF0284C7))),
                    const SizedBox(width: 8),
                    Expanded(child: _metricCard('البينج', '$_livePing ms', Icons.speed, const Color(0xFF10B981))),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _intervalMode,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: 'الفاصل الزمني',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        items: const [
                          DropdownMenuItem(value: '30', child: Text('كل 30 ثانية')),
                          DropdownMenuItem(value: '60', child: Text('كل دقيقة')),
                          DropdownMenuItem(value: '300', child: Text('كل 5 دقائق')),
                          DropdownMenuItem(value: '900', child: Text('كل 15 دقيقة')),
                          DropdownMenuItem(value: 'random', child: Text('عشوائي خلال الساعة')),
                        ],
                        onChanged: _scheduleActive ? null : (v) => setState(() => _intervalMode = v ?? '60'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _targetCount,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: 'عدد القياسات',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        items: const [
                          DropdownMenuItem(value: 3, child: Text('3 مرات')),
                          DropdownMenuItem(value: 5, child: Text('5 مرات')),
                          DropdownMenuItem(value: 10, child: Text('10 مرات')),
                          DropdownMenuItem(value: 20, child: Text('20 مرة')),
                        ],
                        onChanged: _scheduleActive ? null : (v) => setState(() => _targetCount = v ?? 5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(_status, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _testingNow ? null : _measureOnce,
                        icon: const Icon(Icons.bolt, size: 18),
                        label: const Text('قياس مرة الآن'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _scheduleActive ? _stopSchedule : _startScheduledMonitor,
                        icon: Icon(_scheduleActive ? Icons.stop : Icons.alarm_on, size: 18),
                        label: Text(_scheduleActive ? 'إيقاف المنبه' : 'تشغيل المنبه ($_targetCount)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _scheduleActive ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: verdict.bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: verdict.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('🧠 ${verdict.title}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: verdict.text)),
              const SizedBox(height: 4),
              Text(verdict.body, style: TextStyle(fontSize: 13, color: verdict.text, height: 1.5)),
            ],
          ),
        ),
        if (_records.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('📊 الجدول النهائي لنتائج القياس', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(() => _records.clear()),
                        child: const Text('مسح'),
                      ),
                    ],
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columnSpacing: 16,
                      headingRowHeight: 36,
                      dataRowMinHeight: 34,
                      dataRowMaxHeight: 40,
                      columns: const [
                        DataColumn(label: Text('الساعة')),
                        DataColumn(label: Text('الحالة')),
                        DataColumn(label: Text('التحميل')),
                        DataColumn(label: Text('البينج')),
                        DataColumn(label: Text('المتصلين')),
                      ],
                      rows: _records.map((r) {
                        return DataRow(cells: [
                          DataCell(Text(r.timeLabel, style: const TextStyle(fontSize: 12))),
                          DataCell(Text(r.connected ? 'متصل ✅' : 'مفصول ❌', style: const TextStyle(fontSize: 12))),
                          DataCell(Text('${r.downloadMbps.toStringAsFixed(1)} M', style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(Text('${r.pingMs} ms')),
                          DataCell(Text('${r.connectedDevices} أجهزة')),
                        ]);
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🎛️ حاسبة ضبط وتحديد السرعة (QoS)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text('إجمالي سرعة الخط: ${_totalLineMbps.round()} ميجا'),
                Slider(
                  value: _totalLineMbps,
                  min: 5,
                  max: 100,
                  divisions: 19,
                  onChanged: (v) => setState(() => _totalLineMbps = v),
                ),
                Text('عدد الأجهزة: $_usersCount'),
                Slider(
                  value: _usersCount.toDouble(),
                  min: 1,
                  max: 25,
                  divisions: 24,
                  onChanged: (v) => setState(() => _usersCount = v.round()),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F9FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBAE6FD)),
                  ),
                  child: Text(
                    'المناسب لكل جهاز: ${perUserMbps.toStringAsFixed(1)} Mbps ($perUserKbps Kbps) • الاستهلاك: ~$hourlyGb GB/ساعة',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0369A1)),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: widget.onOpenRouterForQos,
                    icon: const Icon(Icons.tune),
                    label: const Text('افتح صفحة الراوتر لضبط السرعة الآن'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _metricCard(String label, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(val, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
        ],
      ),
    );
  }
}

class _SmartVerdict {
  final String title;
  final String body;
  final Color bg;
  final Color border;
  final Color text;
  _SmartVerdict({required this.title, required this.body, required this.bg, required this.border, required this.text});
}
