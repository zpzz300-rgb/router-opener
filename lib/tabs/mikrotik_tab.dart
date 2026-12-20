import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/router_models.dart';
import '../services/mikrotik_api.dart';
import '../services/native_bridge.dart';
import '../services/storage_service.dart';
import '../widgets/qr_widget.dart';

class MikrotikTab extends StatefulWidget {
  final int initialSection;
  final void Function(String ip)? onOpenWebFig;

  const MikrotikTab({
    super.key,
    this.initialSection = 0,
    this.onOpenWebFig,
  });

  @override
  State<MikrotikTab> createState() => _MikrotikTabState();
}

class _MikrotikTabState extends State<MikrotikTab> {
  late int _section; // 0: لوحة، 1: الكروت، 2: المتصلين، 3: السرعات، 4: 50 فكرة
  MikrotikConfig _config = const MikrotikConfig();
  List<MikrotikVoucher> _vouchers = [];
  bool _loading = false;
  bool _connected = false;
  String _statusMsg = 'غير متصل — اضغط إعدادات الاتصال لإدخال بيانات المايكروتيك';
  String _identity = '';
  Map<String, dynamic> _resource = {};
  List<Map<String, dynamic>> _activeUsers = [];
  List<Map<String, dynamic>> _dhcpLeases = [];
  List<Map<String, dynamic>> _queues = [];

  // Voucher generator form state
  int _voucherCount = 10;
  final String _profile = 'default';
  String _rateLimit = '4M/2M';
  String _timeLimit = '1d';
  String _dataLimit = 'غير محدود';
  double _price = 10;
  String _prefix = 'NET';
  bool _numericOnly = true;
  bool _userOnly = true;
  String _ideaSearch = '';

  static const _sectionTitles = [
    'لوحة المايكروتيك',
    'إنشاء كروت النت',
    'المتصلين النشطين',
    'تحديد السرعات (Queues)',
    '50 فكرة للمايكروتيك',
  ];

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    final cfg = await StorageService.loadMikrotikConfig();
    final vouchers = await StorageService.loadMikrotikVouchers();
    if (mounted) {
      setState(() {
        _config = cfg;
        _vouchers = vouchers;
      });
    }
  }

  Future<void> _connectAndFetch() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _statusMsg = 'جاري الاتصال بالمايكروتيك ${_config.host}...';
    });
    final api = MikrotikApi(_config);
    try {
      final identity = await api.getIdentity();
      final res = await api.getSystemResource();
      List<Map<String, dynamic>> active = [];
      List<Map<String, dynamic>> leases = [];
      List<Map<String, dynamic>> queues = [];
      try {
        active = await api.getHotspotActive();
      } catch (_) {}
      try {
        leases = await api.getDhcpLeases();
      } catch (_) {}
      try {
        queues = await api.getSimpleQueues();
      } catch (_) {}

      if (mounted) {
        setState(() {
          _connected = true;
          _identity = identity;
          _resource = res;
          _activeUsers = active;
          _dhcpLeases = leases;
          _queues = queues;
          _statusMsg = 'متصل بـ $identity • RouterOS ${res['version'] ?? ''}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _connected = false;
          _statusMsg = 'تعذر الاتصال (تأكد من تفعيل REST API على RouterOS v7): $e';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showConnectionDialog() async {
    final hostCtrl = TextEditingController(text: _config.host);
    final portCtrl = TextEditingController(text: _config.port.toString());
    final userCtrl = TextEditingController(text: _config.username);
    final passCtrl = TextEditingController(text: _config.password);
    final nameCtrl = TextEditingController(text: _config.networkName);
    bool useHttps = _config.useHttps;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إعدادات الاتصال بالمايكروتيك'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم الشبكة (يظهر على الكروت)', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: hostCtrl,
                          textDirection: TextDirection.ltr,
                          decoration: const InputDecoration(labelText: 'IP السيرفر', border: OutlineInputBorder(), isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 1,
                        child: TextField(
                          controller: portCtrl,
                          textDirection: TextDirection.ltr,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Port', border: OutlineInputBorder(), isDense: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: userCtrl,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'المستخدم (admin)', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'كلمة السر', border: OutlineInputBorder(), isDense: true),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('استخدام HTTPS', style: TextStyle(fontSize: 13)),
                    value: useHttps,
                    onChanged: (v) => setDlg(() => useHttps = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () async {
                  final cfg = MikrotikConfig(
                    host: hostCtrl.text.trim().isEmpty ? '192.168.88.1' : hostCtrl.text.trim(),
                    port: int.tryParse(portCtrl.text.trim()) ?? (useHttps ? 443 : 80),
                    useHttps: useHttps,
                    username: userCtrl.text.trim().isEmpty ? 'admin' : userCtrl.text.trim(),
                    password: passCtrl.text,
                    networkName: nameCtrl.text.trim().isEmpty ? 'شبكة المايكروتيك' : nameCtrl.text.trim(),
                  );
                  await StorageService.saveMikrotikConfig(cfg);
                  if (mounted) setState(() => _config = cfg);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  _connectAndFetch();
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
                child: const Text('حفظ واتصال'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _randomToken(int len, {required bool numeric}) {
    final chars = numeric ? '0123456789' : 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    return List.generate(len, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  Future<void> _generateVouchers() async {
    final now = DateTime.now();
    final batch = '${_prefix.trim().isEmpty ? 'NET' : _prefix.trim()}-${now.hour}${now.minute}';
    final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final created = <MikrotikVoucher>[];
    final existingCodes = _vouchers.map((v) => v.code).toSet();

    for (int i = 0; i < _voucherCount; i++) {
      String code;
      do {
        final suffix = _randomToken(6, numeric: _numericOnly);
        code = _prefix.trim().isEmpty ? suffix : '${_prefix.trim()}$suffix';
      } while (existingCodes.contains(code));
      existingCodes.add(code);

      created.add(MikrotikVoucher(
        code: code,
        password: _userOnly ? '' : _randomToken(4, numeric: true),
        profile: _profile,
        rateLimit: _rateLimit,
        timeLimit: _timeLimit,
        dataLimit: _dataLimit,
        price: _price,
        createdAt: dateStr,
        batchName: batch,
      ));
    }

    final merged = [...created, ..._vouchers];
    setState(() => _vouchers = merged);
    await StorageService.saveMikrotikVouchers(merged);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم إنشاء ${created.length} كارت نت بنجاح! الإجمالي: ${(created.length * _price).toStringAsFixed(0)} ج')),
      );
    }
  }

  Future<void> _pushVouchersToRouter() async {
    if (_vouchers.isEmpty) return;
    if (!_connected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اتصل بالمايكروتيك أولاً، أو استخدم زر «نسخ سكربت .rsc».')),
      );
      return;
    }
    setState(() => _loading = true);
    final api = MikrotikApi(_config);
    int ok = 0;
    for (final v in _vouchers.take(50)) {
      try {
        await api.addHotspotUser(v);
        ok++;
      } catch (_) {}
    }
    if (mounted) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم رفع $ok كارت مباشرة إلى سيرفر المايكروتيك!')),
      );
    }
  }

  void _copyRscScript() {
    if (_vouchers.isEmpty) return;
    final lines = [
      '# ${_config.networkName} - Generated by RouterOpener v3.3.0',
      '/ip hotspot user profile add name="$_profile" rate-limit="$_rateLimit" shared-users=1',
      ..._vouchers.map((v) => v.toRscLine()),
    ].join('\n');
    Clipboard.setData(ClipboardData(text: lines));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم نسخ سكربت ${_vouchers.length} كارت (.rsc) جاهز للصق في Terminal!')),
    );
  }

  void _showVoucherQr(MikrotikVoucher v) {
    final qrPayload = 'http://${_config.host}/login?username=${v.code}&password=${v.password}';
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(_config.networkName),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: QrCodeBox(data: qrPayload, size: 170),
              ),
              const SizedBox(height: 10),
              SelectableText(
                v.code,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 1.5),
              ),
              if (v.password.isNotEmpty)
                Text('كلمة السر: ${v.password}', style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 4),
              Text(
                'المدة: ${v.timeLimit} • السرعة: ${v.rateLimit} • السعر: ${v.price.toStringAsFixed(0)} ج',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                NativeBridge.shareText(
                  'كارت إنترنت - ${_config.networkName}\nالكود: ${v.code}'
                  '${v.password.isNotEmpty ? '\nالباسورد: ${v.password}' : ''}'
                  '\nالمدة: ${v.timeLimit} • السرعة: ${v.rateLimit}',
                );
              },
              child: const Text('مشاركة'),
            ),
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إغلاق')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top header with clean PopupMenuButton selector!
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              PopupMenuButton<int>(
                initialValue: _section,
                onSelected: (i) => setState(() => _section = i),
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                itemBuilder: (ctx) => [
                  const PopupMenuItem(value: 0, child: Row(children: [Icon(Icons.dashboard, color: Color(0xFF0284C7)), SizedBox(width: 8), Text('لوحة المايكروتيك')])),
                  const PopupMenuItem(value: 1, child: Row(children: [Icon(Icons.confirmation_number, color: Color(0xFF10B981)), SizedBox(width: 8), Text('إنشاء كروت النت')])),
                  const PopupMenuItem(value: 2, child: Row(children: [Icon(Icons.people, color: Color(0xFF6366F1)), SizedBox(width: 8), Text('المتصلين النشطين')])),
                  const PopupMenuItem(value: 3, child: Row(children: [Icon(Icons.speed, color: Color(0xFFD97706)), SizedBox(width: 8), Text('تحديد السرعات (Queues)')])),
                  const PopupMenuItem(value: 4, child: Row(children: [Icon(Icons.lightbulb, color: Color(0xFFEF4444)), SizedBox(width: 8), Text('50 فكرة للمايكروتيك')])),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _sectionTitles[_section],
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0369A1)),
                      ),
                      const Icon(Icons.arrow_drop_down, color: Color(0xFF0369A1)),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.settings, color: Color(0xFF334155)),
                tooltip: 'إعدادات الاتصال',
                onPressed: _showConnectionDialog,
              ),
              ElevatedButton.icon(
                onPressed: _loading ? null : _connectAndFetch,
                icon: _loading
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.link, size: 16),
                label: Text(_connected ? 'تحديث' : 'اتصال', style: const TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _connected ? const Color(0xFF10B981) : const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (_section == 0) _buildDashboardSection(),
              if (_section == 1) _buildVoucherSection(),
              if (_section == 2) _buildActiveClientsSection(),
              if (_section == 3) _buildQueuesSection(),
              if (_section == 4) _buildFiftyIdeasSection(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDashboardSection() {
    final totalMem = double.tryParse(_resource['total-memory']?.toString() ?? '0') ?? 0;
    final freeMem = double.tryParse(_resource['free-memory']?.toString() ?? '0') ?? 0;
    final memUsedPct = totalMem > 0 ? ((totalMem - freeMem) / totalMem * 100).round() : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _connected ? _identity : _config.networkName,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(_statusMsg, style: const TextStyle(color: Color(0xFFBFDBFE), fontSize: 12)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _section = 1),
                    icon: const Icon(Icons.confirmation_number, size: 16),
                    label: const Text('إنشاء كروت النت'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => widget.onOpenWebFig?.call(_config.host),
                    icon: const Icon(Icons.open_in_browser, size: 16, color: Colors.white),
                    label: const Text('فتح WebFig', style: TextStyle(color: Colors.white)),
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white54)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_connected) ...[
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.2,
            children: [
              _statBox('المعالج CPU', '${_resource['cpu-load'] ?? 0}%', const Color(0xFF0284C7)),
              _statBox('الرام RAM', '$memUsedPct%', const Color(0xFF6366F1)),
              _statBox('المتصلين Hotspot', '${_activeUsers.length}', const Color(0xFF10B981)),
              _statBox('أجهزة DHCP', '${_dhcpLeases.length}', const Color(0xFFD97706)),
              _statBox('الموديل', '${_resource['board-name'] ?? '-'}', const Color(0xFF334155)),
              _statBox('وقت التشغيل', '${_resource['uptime'] ?? '-'}', const Color(0xFF0D9488)),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('أوامر سريعة (WinBox Terminal)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                const SizedBox(height: 8),
                _cmdRow('نسخ احتياطي كامل', '/system backup save name=backup_auto'),
                _cmdRow('تصدير الإعدادات نصياً', '/export file=config_auto'),
                _cmdRow('إعادة تشغيل السيرفر', '/system reboot'),
                _cmdRow('تفعيل REST API (v7)', '/ip service enable www'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVoucherSection() {
    final totalRevenue = _vouchers.fold<double>(0, (sum, v) => sum + v.price);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('مولّد كروت استخدام النت (Hotspot)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    ActionChip(
                      label: const Text('ساعة • 5 ج'),
                      onPressed: () => setState(() {
                        _timeLimit = '1h';
                        _rateLimit = '4M/2M';
                        _dataLimit = 'غير محدود';
                        _price = 5;
                      }),
                    ),
                    ActionChip(
                      label: const Text('يوم • 10 ج'),
                      onPressed: () => setState(() {
                        _timeLimit = '1d';
                        _rateLimit = '4M/2M';
                        _dataLimit = 'غير محدود';
                        _price = 10;
                      }),
                    ),
                    ActionChip(
                      label: const Text('أسبوع • 40 ج'),
                      onPressed: () => setState(() {
                        _timeLimit = '7d';
                        _rateLimit = '5M/3M';
                        _dataLimit = '5368709120';
                        _price = 40;
                      }),
                    ),
                    ActionChip(
                      label: const Text('شهر • 100 ج'),
                      onPressed: () => setState(() {
                        _timeLimit = '30d';
                        _rateLimit = '6M/3M';
                        _dataLimit = 'غير محدود';
                        _price = 100;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _voucherCount,
                        decoration: const InputDecoration(labelText: 'العدد', isDense: true, border: OutlineInputBorder()),
                        items: const [5, 10, 20, 50, 100]
                            .map((n) => DropdownMenuItem(value: n, child: Text('$n كارت')))
                            .toList(),
                        onChanged: (v) => setState(() => _voucherCount = v ?? 10),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _rateLimit,
                        decoration: const InputDecoration(labelText: 'السرعة', isDense: true, border: OutlineInputBorder()),
                        items: const ['1M/1M', '2M/2M', '4M/2M', '5M/3M', '6M/3M', '10M/5M']
                            .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                            .toList(),
                        onChanged: (v) => setState(() => _rateLimit = v ?? '4M/2M'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: _prefix,
                        decoration: const InputDecoration(labelText: 'بادئة الكود', isDense: true, border: OutlineInputBorder()),
                        onChanged: (v) => _prefix = v,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        initialValue: _price.toStringAsFixed(0),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'السعر (جنيه)', isDense: true, border: OutlineInputBorder()),
                        onChanged: (v) => _price = double.tryParse(v) ?? 0,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('أرقام فقط', style: TextStyle(fontSize: 12)),
                        value: _numericOnly,
                        onChanged: (v) => setState(() => _numericOnly = v ?? true),
                      ),
                    ),
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('كود بدون باسورد', style: TextStyle(fontSize: 12)),
                        value: _userOnly,
                        onChanged: (v) => setState(() => _userOnly = v ?? true),
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _generateVouchers,
                    icon: const Icon(Icons.auto_awesome),
                    label: Text('توليد $_voucherCount كارت الآن', style: const TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (_vouchers.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                onPressed: _copyRscScript,
                icon: const Icon(Icons.code, size: 16),
                label: const Text('نسخ سكربت .rsc'),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
              ),
              OutlinedButton.icon(
                onPressed: _pushVouchersToRouter,
                icon: const Icon(Icons.cloud_upload, size: 16),
                label: const Text('رفع للسيرفر'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  final text = _vouchers.take(50).map((v) => '${v.code}${v.password.isNotEmpty ? ' / ${v.password}' : ''} (${v.timeLimit} - ${v.price.toStringAsFixed(0)}ج)').join('\n');
                  NativeBridge.shareText('كروت ${_config.networkName}:\n$text');
                },
                icon: const Icon(Icons.share, size: 16),
                label: const Text('مشاركة'),
              ),
              TextButton.icon(
                onPressed: () async {
                  setState(() => _vouchers = []);
                  await StorageService.saveMikrotikVouchers([]);
                },
                icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444), size: 16),
                label: const Text('مسح الكل', style: TextStyle(color: Color(0xFFEF4444))),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'المحفوظ: ${_vouchers.length} كارت • إجمالي القيمة: ${totalRevenue.toStringAsFixed(0)} جنيه',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
          ),
          const SizedBox(height: 8),
          ..._vouchers.take(60).map((v) => Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE2E8F0))),
                child: ListTile(
                  dense: true,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFD1FAE5),
                    child: Icon(Icons.confirmation_number, color: Color(0xFF047857), size: 18),
                  ),
                  title: Text(
                    v.code,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, letterSpacing: 1.0),
                  ),
                  subtitle: Text(
                    '${v.password.isNotEmpty ? 'سر: ${v.password} • ' : ''}${v.timeLimit} • ${v.rateLimit} • ${v.price.toStringAsFixed(0)} ج',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.qr_code_2, color: Color(0xFF0284C7)),
                    onPressed: () => _showVoucherQr(v),
                  ),
                ),
              )),
        ],
      ],
    );
  }

  Widget _buildActiveClientsSection() {
    if (!_connected) {
      return Card(
        elevation: 0,
        color: Colors.white,
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('اتصل بسيرفر المايكروتيك لعرض المتصلين النشطين وأسماء أجهزة DHCP الحقيقية.', textAlign: TextAlign.center),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('نشطين Hotspot (${_activeUsers.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 6),
        ..._activeUsers.map((u) => Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.person, color: Color(0xFF10B981)),
                title: Text(u['user']?.toString() ?? 'user', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${u['address'] ?? ''} • ${u['mac-address'] ?? ''} • ${u['uptime'] ?? ''}'),
                trailing: IconButton(
                  icon: const Icon(Icons.block, color: Color(0xFFEF4444)),
                  tooltip: 'فصل العميل',
                  onPressed: () async {
                    final id = u['.id']?.toString();
                    if (id == null) return;
                    try {
                      await MikrotikApi(_config).removeHotspotActive(id);
                      _connectAndFetch();
                    } catch (_) {}
                  },
                ),
              ),
            )),
        const SizedBox(height: 10),
        Text('أجهزة DHCP بأسمائها الحقيقية (${_dhcpLeases.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 6),
        ..._dhcpLeases.map((l) => Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.devices, color: Color(0xFF0284C7)),
                title: Text(l['host-name']?.toString().isNotEmpty == true ? l['host-name'].toString() : 'جهاز شبكة'),
                subtitle: Text('${l['address'] ?? ''} • ${l['mac-address'] ?? ''}'),
              ),
            )),
      ],
    );
  }

  Widget _buildQueuesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 0,
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('أوامر Simple Queue لتحديد السرعات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 8),
                _cmdRow('تحديد جهاز 2 ميجا رفع / 4 ميجا تحميل', '/queue simple add name="Client_1" target=192.168.88.10/32 max-limit=2M/4M'),
                _cmdRow('تحديد شبكة الضيوف 5 ميجا', '/queue simple add name="Guest_Net" target=192.168.88.0/24 max-limit=2M/5M'),
              ],
            ),
          ),
        ),
        if (_queues.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('الـ Queues النشطة (${_queues.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
          ..._queues.map((q) => Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.only(top: 6),
                child: ListTile(
                  dense: true,
                  title: Text(q['name']?.toString() ?? 'queue'),
                  subtitle: Text('${q['target'] ?? ''} • max-limit: ${q['max-limit'] ?? ''}'),
                ),
              )),
        ],
      ],
    );
  }

  Widget _buildFiftyIdeasSection() {
    final q = _ideaSearch.trim().toLowerCase();
    final filtered = q.isEmpty
        ? kMikrotikFiftyIdeas
        : kMikrotikFiftyIdeas.where((i) => i.title.toLowerCase().contains(q) || i.category.toLowerCase().contains(q) || i.description.toLowerCase().contains(q)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          decoration: InputDecoration(
            hintText: 'ابحث في الـ 50 فكرة للمايكروتيك...',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onChanged: (v) => setState(() => _ideaSearch = v),
        ),
        const SizedBox(height: 10),
        ...filtered.map((idea) => Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE2E8F0))),
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: idea.implemented ? const Color(0xFFD1FAE5) : const Color(0xFFE0F2FE),
                  child: Text(
                    '${idea.number}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: idea.implemented ? const Color(0xFF047857) : const Color(0xFF0369A1),
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(child: Text(idea.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5))),
                    if (idea.implemented)
                      const Text('✓ مفعلة', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
                  ],
                ),
                subtitle: Text('${idea.category} • ${idea.description}', style: const TextStyle(fontSize: 11)),
              ),
            )),
      ],
    );
  }

  Widget _statBox(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _cmdRow(String label, String cmd) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                Text(cmd, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 10.5, color: Color(0xFF0284C7)), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 17),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: cmd));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الأمر!')));
            },
          ),
        ],
      ),
    );
  }
}
