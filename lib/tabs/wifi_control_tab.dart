import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/router_models.dart';
import '../services/storage_service.dart';
import '../widgets/qr_widget.dart';

class WifiControlTab extends StatefulWidget {
  final RouterLiveSnapshot? snapshot;
  final void Function(String action, String payload) onRunRouterAction;

  const WifiControlTab({
    super.key,
    required this.snapshot,
    required this.onRunRouterAction,
  });

  @override
  State<WifiControlTab> createState() => _WifiControlTabState();
}

class _WifiControlTabState extends State<WifiControlTab> {
  List<WifiSsidProfile> _ssids = [];
  List<WhitelistEntry> _whitelist = [];
  Map<String, double> _deviceLimits = {};
  bool _whitelistEnabled = false;
  bool _lockNetwork = false;
  int _section = 0; // 0: الشبكات, 1: القائمة البيضاء, 2: تحديد السرعات
  bool _loaded = false;

  static const List<double> _speedPresets = [0, 1, 2, 5, 10, 20];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ssids = await StorageService.loadSsidProfiles();
    final wl = await StorageService.loadWhitelist();
    final wlOn = await StorageService.loadWhitelistEnabled();
    final lock = await StorageService.loadLockNetwork();
    final limits = await StorageService.loadDeviceSpeedLimits();
    if (mounted) {
      setState(() {
        _ssids = ssids;
        _whitelist = wl;
        _whitelistEnabled = wlOn;
        _lockNetwork = lock;
        _deviceLimits = limits;
        _loaded = true;
      });
    }
  }

  Future<void> _updateSsid(int index, WifiSsidProfile updated) async {
    final list = List<WifiSsidProfile>.from(_ssids);
    list[index] = updated;
    setState(() => _ssids = list);
    await StorageService.saveSsidProfiles(list);
  }

  Future<void> _setDeviceSpeedLimit(String mac, double mbps) async {
    final key = mac.toUpperCase();
    final updated = Map<String, double>.from(_deviceLimits);
    if (mbps <= 0) {
      updated.remove(key);
    } else {
      updated[key] = mbps;
    }
    setState(() => _deviceLimits = updated);
    await StorageService.saveDeviceSpeedLimits(updated);
  }

  String _formatLimit(double mbps) => mbps <= 0 ? 'مفتوح' : '${mbps.toStringAsFixed(0)} Mbps';
  int _toKbps(double mbps) => (mbps * 1024).round();

  Future<void> _editSsidDialog(int index) async {
    final s = _ssids[index];
    final nameCtrl = TextEditingController(text: s.name);
    final passCtrl = TextEditingController(text: s.password);
    final maxCtrl = TextEditingController(text: s.maxClients.toString());
    bool hidden = s.hidden;
    bool isolation = s.clientIsolation;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('تعديل ${s.id} (${s.band})'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم الشبكة (SSID)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'كلمة سر الواي فاي',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: maxCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'أقصى عدد متصلين (0 = مفتوح)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إخفاء اسم الشبكة (Hidden)', style: TextStyle(fontSize: 13)),
                    value: hidden,
                    onChanged: (v) => setDlg(() => hidden = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('عزل الأجهزة عن الشبكة الرئيسية', style: TextStyle(fontSize: 13)),
                    value: isolation,
                    onChanged: (v) => setDlg(() => isolation = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () {
                  final maxC = int.tryParse(maxCtrl.text.trim()) ?? 0;
                  _updateSsid(
                    index,
                    s.copyWith(
                      name: nameCtrl.text.trim().isEmpty ? s.name : nameCtrl.text.trim(),
                      password: passCtrl.text,
                      hidden: hidden,
                      clientIsolation: isolation,
                      maxClients: maxC.clamp(0, 64),
                    ),
                  );
                  Navigator.of(ctx).pop();
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSsidQr(WifiSsidProfile s) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('باركود ${s.name}'),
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
                child: QrCodeBox(data: s.toWifiQrPayload(), size: 190),
              ),
              const SizedBox(height: 10),
              Text(
                '${s.band} • ${s.hidden ? "شبكة مخفية" : "شبكة ظاهرة"} • حد السرعة: ${_formatLimit(s.speedLimitMbps)}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إغلاق')),
          ],
        ),
      ),
    );
  }

  Future<void> _addWhitelistDialog({String? initialMac, String? initialName}) async {
    final macCtrl = TextEditingController(text: initialMac ?? '');
    final nameCtrl = TextEditingController(text: initialName ?? '');
    String tag = 'عائلة';
    double limit = 0;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إضافة جهاز للقائمة البيضاء'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم الجهاز (مثال: موبايل محمد)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: macCtrl,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'عنوان MAC (AA:BB:CC:DD:EE:FF)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: tag,
                    decoration: const InputDecoration(
                      labelText: 'التصنيف',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const ['عائلة', 'شغل', 'ضيف', 'كاميرا', 'أخرى']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) => setDlg(() => tag = v ?? 'عائلة'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<double>(
                    initialValue: limit,
                    decoration: const InputDecoration(
                      labelText: 'تحديد السرعة لهذا الجهاز',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: _speedPresets
                        .map((p) => DropdownMenuItem(value: p, child: Text(_formatLimit(p))))
                        .toList(),
                    onChanged: (v) => setDlg(() => limit = v ?? 0),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () async {
                  final mac = macCtrl.text.trim().toUpperCase();
                  if (mac.isEmpty) return;
                  final entry = WhitelistEntry(
                    mac: mac,
                    name: nameCtrl.text.trim().isEmpty ? 'جهاز مسموح' : nameCtrl.text.trim(),
                    tag: tag,
                    speedLimitMbps: limit,
                    addedAt: DateTime.now().toIso8601String().substring(0, 10),
                  );
                  final list = List<WhitelistEntry>.from(_whitelist)
                    ..removeWhere((e) => e.mac == mac)
                    ..insert(0, entry);
                  setState(() => _whitelist = list);
                  await StorageService.saveWhitelist(list);
                  if (limit > 0) await _setDeviceSpeedLimit(mac, limit);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white),
                child: const Text('إضافة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _importCurrentClientsToWhitelist() async {
    final clients = widget.snapshot?.clients ?? const [];
    if (clients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اسحب بيانات الراوتر من تبويب «المراقبة» أولاً لاستيراد المتصلين.')),
      );
      return;
    }
    final list = List<WhitelistEntry>.from(_whitelist);
    int added = 0;
    for (final c in clients) {
      if (c.mac.isEmpty) continue;
      if (!list.any((e) => e.mac == c.mac.toUpperCase())) {
        list.add(WhitelistEntry(
          mac: c.mac.toUpperCase(),
          name: c.name,
          tag: 'عائلة',
          addedAt: DateTime.now().toIso8601String().substring(0, 10),
        ));
        added++;
      }
    }
    setState(() => _whitelist = list);
    await StorageService.saveWhitelist(list);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم استيراد $added جهاز جديد إلى القائمة البيضاء!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              _sectionBtn(0, Icons.wifi_tethering, 'الشبكات'),
              const SizedBox(width: 6),
              _sectionBtn(1, Icons.verified_user, 'القائمة البيضاء'),
              const SizedBox(width: 6),
              _sectionBtn(2, Icons.speed, 'تحديد السرعات'),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (_section == 0) _buildMultiSsidSection(),
              if (_section == 1) _buildWhitelistSection(),
              if (_section == 2) _buildSpeedLimitSection(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionBtn(int idx, IconData icon, String label) {
    final active = _section == idx;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _section = idx),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF0284C7) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: active ? Colors.white : const Color(0xFF475569)),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: active ? Colors.white : const Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMultiSsidSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'إدارة أكثر من شبكة واي فاي (الرئيسية + الضيوف + الإخفاء)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
        ),
        const SizedBox(height: 4),
        const Text(
          'اضبط الشبكات الإضافية، فعّل الإخفاء (Hidden SSID) أو عزل الضيوف، ثم اضغط «فتح في الراوتر» للتطبيق المباشر.',
          style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 10),
        ...List.generate(_ssids.length, (i) {
          final s = _ssids[i];
          return Card(
            elevation: 0,
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: s.enabled ? const Color(0xFF0284C7) : const Color(0xFFE2E8F0)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: s.band == '5GHz' ? const Color(0xFFD1FAE5) : const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${s.id} • ${s.band}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: s.band == '5GHz' ? const Color(0xFF047857) : const Color(0xFF0369A1),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(s.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                      ),
                      Switch(
                        value: s.enabled,
                        onChanged: (v) => _updateSsid(i, s.copyWith(enabled: v)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('الاسم: ${s.name}', style: const TextStyle(fontSize: 11)),
                      ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(s.hidden ? Icons.visibility_off : Icons.visibility, size: 15),
                        label: Text(s.hidden ? 'مخفية' : 'ظاهرة', style: const TextStyle(fontSize: 11)),
                        onPressed: () => _updateSsid(i, s.copyWith(hidden: !s.hidden)),
                      ),
                      if (s.clientIsolation)
                        const Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text('معزولة', style: TextStyle(fontSize: 11)),
                        ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('حد: ${_formatLimit(s.speedLimitMbps)}', style: const TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _editSsidDialog(i),
                        icon: const Icon(Icons.edit, size: 15),
                        label: const Text('تعديل', style: TextStyle(fontSize: 11.5)),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: () => _showSsidQr(s),
                        icon: const Icon(Icons.qr_code_2, size: 15),
                        label: const Text('QR', style: TextStyle(fontSize: 11.5)),
                      ),
                      const Spacer(),
                      ElevatedButton.icon(
                        onPressed: () => widget.onRunRouterAction('open_ssid', s.id),
                        icon: const Icon(Icons.open_in_new, size: 15),
                        label: const Text('تطبيق بالراوتر', style: TextStyle(fontSize: 11.5)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildWhitelistSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 0,
          color: _lockNetwork ? const Color(0xFFFEF2F2) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: _lockNetwork ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('وضع القائمة البيضاء (Whitelist)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('السماح فقط للأجهزة المسجلة أدناه بالاتصال', style: TextStyle(fontSize: 11)),
                value: _whitelistEnabled,
                onChanged: (v) async {
                  setState(() => _whitelistEnabled = v);
                  await StorageService.saveWhitelistEnabled(v);
                },
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('إغلاق الطوارئ (Lock Network)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFFB91C1C))),
                subtitle: const Text('منع أي جهاز جديد مؤقتاً مع إبقاء الموجودين', style: TextStyle(fontSize: 11)),
                value: _lockNetwork,
                onChanged: (v) async {
                  setState(() => _lockNetwork = v);
                  await StorageService.saveLockNetwork(v);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ElevatedButton.icon(
              onPressed: () => _addWhitelistDialog(),
              icon: const Icon(Icons.add, size: 17),
              label: const Text('إضافة جهاز', style: TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white),
            ),
            OutlinedButton.icon(
              onPressed: _importCurrentClientsToWhitelist,
              icon: const Icon(Icons.download, size: 16),
              label: const Text('استيراد المتصلين', style: TextStyle(fontSize: 12)),
            ),
            OutlinedButton.icon(
              onPressed: () {
                final jsonStr = jsonEncode(_whitelist.map((e) => e.toJson()).toList());
                Clipboard.setData(ClipboardData(text: jsonStr));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم نسخ القائمة البيضاء كـ JSON!')),
                );
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('نسخ JSON', style: TextStyle(fontSize: 12)),
            ),
            ElevatedButton.icon(
              onPressed: () => widget.onRunRouterAction('open_acl', ''),
              icon: const Icon(Icons.shield, size: 16),
              label: const Text('تطبيق ACL في الراوتر', style: TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_whitelist.isEmpty)
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'القائمة البيضاء فارغة. اضغط «استيراد المتصلين» لإضافة أجهزة بيتك الحالية بسرعة.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          ..._whitelist.map((e) => Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: e.isRandomizedMac ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0)),
                ),
                child: ListTile(
                  dense: true,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFD1FAE5),
                    child: Icon(Icons.verified_user, color: Color(0xFF047857), size: 18),
                  ),
                  title: Row(
                    children: [
                      Expanded(child: Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                      if (e.isRandomizedMac)
                        Container(
                          margin: const EdgeInsets.only(left: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('MAC عشوائي!', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFFB45309))),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(e.tag, style: const TextStyle(fontSize: 10)),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    '${e.mac}${e.speedLimitMbps > 0 ? " • حد: ${_formatLimit(e.speedLimitMbps)}" : ""}',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.copy, size: 16),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: e.mac));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تم نسخ ${e.mac}')),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFEF4444)),
                        onPressed: () async {
                          final list = List<WhitelistEntry>.from(_whitelist)..removeWhere((x) => x.mac == e.mac);
                          setState(() => _whitelist = list);
                          await StorageService.saveWhitelist(list);
                        },
                      ),
                    ],
                  ),
                ),
              )),
      ],
    );
  }

  Widget _buildSpeedLimitSection() {
    final clients = widget.snapshot?.clients ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 0,
          color: const Color(0xFFE0F2FE),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.speed, color: Color(0xFF0369A1), size: 28),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('تحديد السرعات (QoS / Rate Limit)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF0C4A6E))),
                      Text(
                        'حدد أقصى سرعة لكل شبكة أو لكل جهاز وانسخ القيمة بالكيلوبت لتطبيقها في الراوتر.',
                        style: TextStyle(fontSize: 11, color: Color(0xFF075985)),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () => widget.onRunRouterAction('open_qos', ''),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text('فتح QoS', style: TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('تحديد السرعة حسب الشبكة (SSID)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 6),
        ...List.generate(_ssids.length, (i) {
          final s = _ssids[i];
          return Card(
            elevation: 0,
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${s.id} • ${s.name} (${s.band})',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                        ),
                      ),
                      Text(
                        s.speedLimitMbps > 0 ? '${_toKbps(s.speedLimitMbps)} kbps' : 'مفتوح',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0284C7)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: _speedPresets.map((p) {
                      final selected = s.speedLimitMbps == p;
                      return ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(p == 0 ? 'مفتوح' : '${p.toInt()}M', style: const TextStyle(fontSize: 11)),
                        selected: selected,
                        onSelected: (_) => _updateSsid(i, s.copyWith(speedLimitMbps: p)),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 12),
        const Text('تحديد السرعة لكل جهاز متصل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 6),
        if (clients.isEmpty)
          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'اسحب بيانات المتصلين من تبويب «المراقبة» لتحديد سرعة كل جهاز هنا بضغطة واحدة.',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          ...clients.map((c) {
            final cur = _deviceLimits[c.mac.toUpperCase()] ?? 0;
            return Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${c.name} (${c.ipv4})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                        ),
                        if (cur > 0)
                          TextButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: _toKbps(cur).toString()));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('تم نسخ الحد: ${_toKbps(cur)} kbps')),
                              );
                            },
                            icon: const Icon(Icons.copy, size: 14),
                            label: Text('${_toKbps(cur)} kbps', style: const TextStyle(fontSize: 11)),
                          )
                        else
                          const Text('مفتوح', style: TextStyle(fontSize: 11, color: Color(0xFF10B981))),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      children: _speedPresets.map((p) {
                        return ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(p == 0 ? 'مفتوح' : '${p.toInt()}M', style: const TextStyle(fontSize: 11)),
                          selected: cur == p,
                          onSelected: (_) => _setDeviceSpeedLimit(c.mac, p),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
