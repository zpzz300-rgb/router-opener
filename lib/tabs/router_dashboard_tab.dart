import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/router_models.dart';
import '../services/native_bridge.dart';
import '../services/storage_service.dart';

class RouterDashboardTab extends StatefulWidget {
  final RouterLiveSnapshot? snapshot;
  final List<SavedRouter> savedRouters;
  final Set<String> knownMacs;
  final void Function(SavedRouter updated) onUpsertRouter;
  final void Function(String mac) onMarkKnown;
  final void Function(String ip, {String? autoUser, String? autoPass, bool autoSubmit}) onOpenBrowser;
  final Future<void> Function() onSyncFromRouter;
  final VoidCallback onJumpToDevicesTab;
  final VoidCallback? onJumpToControlTab;
  final VoidCallback? onJumpToMikrotikTab;
  final bool updateAvailable;
  final bool downloadingUpdate;
  final int downloadPct;
  final bool updateReadyToInstall;
  final VoidCallback? onUpdateTap;

  const RouterDashboardTab({
    super.key,
    required this.snapshot,
    required this.savedRouters,
    required this.knownMacs,
    required this.onUpsertRouter,
    required this.onMarkKnown,
    required this.onOpenBrowser,
    required this.onSyncFromRouter,
    required this.onJumpToDevicesTab,
    this.onJumpToControlTab,
    this.onJumpToMikrotikTab,
    this.updateAvailable = false,
    this.downloadingUpdate = false,
    this.downloadPct = 0,
    this.updateReadyToInstall = false,
    this.onUpdateTap,
  });

  @override
  State<RouterDashboardTab> createState() => _RouterDashboardTabState();
}

class _RouterDashboardTabState extends State<RouterDashboardTab> {
  WifiStatusInfo? _wifi;
  List<NetworkDevice> _lanDevices = [];
  Map<String, String> _nicknames = {};
  bool _scanning = false;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _refreshLocal();
  }

  Future<void> _refreshLocal() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    try {
      final wifi = await NativeBridge.getWifiInfo();
      final nicks = await StorageService.loadNicknames();
      final list = await NativeBridge.scanDevices(wifi.gateway, wifi.selfIp, nicks);
      if (mounted) {
        setState(() {
          _wifi = wifi;
          _nicknames = nicks;
          _lanDevices = list;
        });
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _syncAll() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      await _refreshLocal();
      await widget.onSyncFromRouter();
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  SavedRouter? get _primaryRouter {
    final gw = _wifi?.gateway ?? widget.snapshot?.routerIp ?? '192.168.1.1';
    for (final r in widget.savedRouters) {
      if (r.ip == gw) return r;
    }
    return widget.savedRouters.isNotEmpty ? widget.savedRouters.first : null;
  }

  Future<void> _showQuickCredentialsDialog() async {
    final existing = _primaryRouter;
    final ipCtrl = TextEditingController(text: existing?.ip ?? _wifi?.gateway ?? '192.168.1.1');
    final userCtrl = TextEditingController(text: existing?.adminUser ?? 'admin');
    final passCtrl = TextEditingController(text: existing?.adminPass ?? '');
    bool obscure = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('بيانات الدخول السريع للراوتر'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'تُحفظ محلياً على موبايلك فقط لتسجيل الدخول ومراقبة الراوتر بضغطة واحدة.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ipCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'عنوان الراوتر IP',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: userCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'اسم المستخدم (admin)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: obscure,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'كلمة السر',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: IconButton(
                      icon: Icon(obscure ? Icons.visibility_off : Icons.visibility, size: 18),
                      onPressed: () => setDlg(() => obscure = !obscure),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () {
                  final updated = SavedRouter(
                    id: existing?.id.isNotEmpty == true ? existing!.id : 'default_1',
                    name: existing?.name.isNotEmpty == true ? existing!.name : 'الراوتر الرئيسي',
                    ip: ipCtrl.text.trim().isEmpty ? '192.168.1.1' : ipCtrl.text.trim(),
                    brand: existing?.brand ?? 'WE / ZTE',
                    adminUser: userCtrl.text.trim().isEmpty ? 'admin' : userCtrl.text.trim(),
                    adminPass: passCtrl.text,
                    wifiSsid: existing?.wifiSsid ?? '',
                    wifiPass: existing?.wifiPass ?? '',
                    clientName: existing?.clientName ?? '',
                    lineUser: existing?.lineUser ?? '',
                    notes: existing?.notes ?? '',
                    updatedAt: DateTime.now().toIso8601String(),
                  );
                  widget.onUpsertRouter(updated);
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم حفظ بيانات الدخول السريع على هاتفك!')),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                ),
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snap = widget.snapshot;
    final hasSnap = snap != null && (snap.linkStatus.isNotEmpty || snap.clients.isNotEmpty || snap.model.isNotEmpty);
    final score = hasSnap ? snap.computeHealthScore() : null;
    final notes = hasSnap ? snap.buildAdviceNotes() : <String>[];
    final primary = _primaryRouter;
    final gwIp = _wifi?.gateway ?? primary?.ip ?? '192.168.1.1';

    final scoreColor = score == null
        ? const Color(0xFF64748B)
        : score >= 8.5
            ? const Color(0xFF10B981)
            : score >= 6.5
                ? const Color(0xFFF59E0B)
                : const Color(0xFFEF4444);

    return RefreshIndicator(
      onRefresh: _syncAll,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWideFold = constraints.maxWidth >= 650;
          final mainCards = <Widget>[
          if (widget.updateAvailable || widget.updateReadyToInstall || widget.downloadingUpdate) ...[
            InkWell(
              onTap: widget.onUpdateTap,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: widget.updateReadyToInstall ? const Color(0xFFD1FAE5) : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: widget.updateReadyToInstall ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: widget.updateReadyToInstall ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.updateReadyToInstall
                            ? 'التحديث جاهز للتثبيت الآن — اضغط للتثبيت'
                            : widget.downloadingUpdate
                                ? 'جاري تحميل التحديث في الخلفية: ${widget.downloadPct}%'
                                : 'يتوفر إصدار جديد من التطبيق — اضغط للتحديث',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: widget.updateReadyToInstall ? const Color(0xFF065F46) : const Color(0xFF991B1B),
                        ),
                      ),
                    ),
                    const Icon(Icons.system_update, size: 19),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          // Hero connection & health card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasSnap && snap.model.isNotEmpty ? 'راوتر ${snap.model}' : 'مراقبة الراوتر الحية',
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'IP: $gwIp  •  ${_wifi?.ssid ?? "Wi-Fi"}',
                            style: const TextStyle(color: Color(0xFFE0F2FE), fontSize: 12),
                          ),
                          if (hasSnap && snap.capturedAt.isNotEmpty)
                            Text(
                              'آخر تحديث: ${snap.capturedAt}',
                              style: const TextStyle(color: Color(0xFFBAE6FD), fontSize: 11),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Text(
                            score != null ? '${score.toStringAsFixed(1)}/10' : '--',
                            style: TextStyle(color: scoreColor, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          Text(
                            score == null
                                ? 'غير مزامن'
                                : score >= 8.5
                                    ? 'ممتاز'
                                    : score >= 6.5
                                        ? 'جيد'
                                        : 'تحذير',
                            style: TextStyle(color: scoreColor, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          widget.onOpenBrowser(
                            gwIp,
                            autoUser: primary?.adminUser ?? 'admin',
                            autoPass: primary?.adminPass,
                            autoSubmit: (primary?.adminPass.isNotEmpty ?? false),
                          );
                        },
                        icon: const Icon(Icons.login, size: 17),
                        label: Text(
                          (primary?.adminPass.isNotEmpty ?? false) ? 'دخول تلقائي' : 'فتح الراوتر',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF0369A1),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _syncing ? null : _syncAll,
                        icon: _syncing
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.sync, size: 17),
                        label: const Text(
                          'مزامنة الآن',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _showQuickCredentialsDialog,
                      tooltip: 'حفظ باسورد الراوتر',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white24,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.key, size: 19),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),
          if (widget.onJumpToControlTab != null)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: widget.onJumpToControlTab,
                icon: const Icon(Icons.tune, size: 18, color: Color(0xFF0284C7)),
                label: const Text(
                  'التحكم المتقدم: أكثر من شبكة • القائمة البيضاء • تحديد السرعات',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFBAE6FD)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          if (widget.onJumpToMikrotikTab != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: widget.onJumpToMikrotikTab,
                icon: const Icon(Icons.confirmation_number, size: 18, color: Color(0xFF10B981)),
                label: const Text(
                  'المايكروتيك وكروت استخدام النت (Hotspot • 50 فكرة)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF065F46)),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xFFECFDF5),
                  side: const BorderSide(color: Color(0xFFA7F3D0)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (!hasSnap)
            Card(
              elevation: 0,
              color: const Color(0xFFFFFBEB),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFFDE68A)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.info_outline, color: Color(0xFFD97706), size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'كيف تسحب كل قراءات الراوتر تلقائياً؟',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF92400E)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '1) اضغط أيقونة المفتاح بالأعلى لحفظ باسورد الراوتر على موبايلك (اختياري).\n'
                      '2) اضغط «دخول تلقائي» وسجل الدخول في تبويب الراوتر.\n'
                      '3) اضغط «سحب للمراقبة» أو «مزامنة الآن» وستظهر هنا السرعة، التشويش، الـ FEC/CRC، الواي فاي، وجميع الأجهزة المتصلة.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF78350F), height: 1.5),
                    ),
                  ],
                ),
              ),
            ),

          if (notes.isNotEmpty) ...[
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.health_and_safety, color: Color(0xFF0284C7), size: 18),
                        SizedBox(width: 6),
                        Text('التشخيص الذكي للخط والأمان', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...notes.map(
                      (n) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('• ', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0284C7))),
                            Expanded(child: Text(n, style: const TextStyle(fontSize: 12, color: Color(0xFF334155)))),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (hasSnap && (snap.actualDownKbps > 0 || snap.snrDownDb > 0 || snap.linkStatus.isNotEmpty)) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text('حالة خط الإنترنت (DSL)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.15,
              children: [
                _metricTile(
                  'السرعة الفعلية',
                  '${snap.actualDownMbps.toStringAsFixed(1)} / ${snap.actualUpMbps.toStringAsFixed(1)} Mbps',
                  'تحميل / رفع',
                  Icons.speed,
                  const Color(0xFF0284C7),
                ),
                _metricTile(
                  'أقصى استيعاب للخط',
                  '${snap.attainableDownMbps.toStringAsFixed(1)} / ${snap.attainableUpMbps.toStringAsFixed(1)} Mbps',
                  snap.modulation.isNotEmpty ? snap.modulation : 'VDSL/ADSL',
                  Icons.trending_up,
                  const Color(0xFF10B981),
                ),
                _metricTile(
                  'التشويش SNR',
                  '${snap.snrDownDb.toStringAsFixed(1)} / ${snap.snrUpDb.toStringAsFixed(1)} dB',
                  snap.snrDownDb >= 8 ? 'جيد / مستقر' : 'منخفض — راقب الخط',
                  Icons.graphic_eq,
                  snap.snrDownDb >= 8 ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                ),
                _metricTile(
                  'الفقد Attenuation',
                  '${snap.attenuationDownDb.toStringAsFixed(1)} / ${snap.attenuationUpDb.toStringAsFixed(1)} dB',
                  snap.attenuationDownDb <= 20 ? 'قريب من الكابينة' : 'مسافة متوسطة/بعيدة',
                  Icons.cable,
                  const Color(0xFF6366F1),
                ),
                _metricTile(
                  'أخطاء CRC',
                  '${snap.crcDown} / ${snap.crcUp}',
                  snap.crcDown == 0 && snap.crcUp == 0 ? 'ممتاز بدون تقطيع' : 'يوجد أخطاء',
                  Icons.error_outline,
                  snap.crcDown == 0 && snap.crcUp == 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                ),
                _metricTile(
                  'أخطاء FEC',
                  '${snap.fecDown} / ${snap.fecUp}',
                  snap.uptime.isNotEmpty ? 'تشغيل: ${snap.uptime}' : 'أخطاء مصححة تلقائياً',
                  Icons.build_circle_outlined,
                  snap.fecDown > 20000 ? const Color(0xFFF59E0B) : const Color(0xFF0284C7),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          if (hasSnap && (snap.wifi24Channel.isNotEmpty || snap.wifi5Channel.isNotEmpty || snap.firewallLevel.isNotEmpty)) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text('الواي فاي والأمان', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            ),
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    _statusRow(
                      Icons.wifi,
                      'شبكة 2.4GHz',
                      snap.wifi24On
                          ? 'مفعلة • قناة ${snap.wifi24Channel.isEmpty ? "-" : snap.wifi24Channel} • ${snap.wifi24Enc.isEmpty ? "WPA2" : snap.wifi24Enc}'
                          : 'متوقفة',
                      snap.wifi24On ? const Color(0xFF0284C7) : const Color(0xFF94A3B8),
                    ),
                    const Divider(height: 16),
                    _statusRow(
                      Icons.wifi_tethering,
                      'شبكة 5GHz',
                      snap.wifi5On
                          ? 'مفعلة • قناة ${snap.wifi5Channel.isEmpty ? "-" : snap.wifi5Channel} • ${snap.wifi5Enc.isEmpty ? "WPA2" : snap.wifi5Enc}'
                          : 'متوقفة',
                      snap.wifi5On ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
                    ),
                    const Divider(height: 16),
                    _statusRow(
                      Icons.shield_outlined,
                      'الجدار الناري و WPS',
                      'Firewall: ${snap.firewallOn ? (snap.firewallLevel.isEmpty ? "On" : snap.firewallLevel) : "Off"}'
                          ' • WPS: ${snap.wpsEnabled ? "مفعل (تحذير)" : "مغلق ✓"}',
                      snap.wpsEnabled ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          ];
          final devicesCol = <Widget>[
            Row(
              children: [
                const Expanded(
                  child: Text('الأجهزة المتصلة الآن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                ),
                TextButton.icon(
                  onPressed: widget.onJumpToDevicesTab,
                  icon: const Icon(Icons.open_in_new, size: 15),
                  label: const Text('فحص كامل وحظر', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            _buildClientsSection(snap),
          ];

          if (isWideFold) {
            // Galaxy Z Fold 6 inner screen: crisp 2-column dashboard
            return ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: mainCards)),
                    const SizedBox(width: 14),
                    Expanded(flex: 5, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: devicesCol)),
                  ],
                ),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [...mainCards, ...devicesCol],
          );
        },
      ),
    );
  }

  Widget _buildClientsSection(RouterLiveSnapshot? snap) {
    final routerClients = snap?.clients ?? const [];
    if (routerClients.isNotEmpty) {
      return Column(
        children: routerClients.map((c) {
          final isNew = c.mac.isNotEmpty && widget.knownMacs.isNotEmpty && !widget.knownMacs.contains(c.mac.toUpperCase());
          final label = _nicknames[c.mac] ?? _nicknames[c.ipv4] ?? c.name;
          return Card(
            elevation: 0,
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: isNew ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0)),
            ),
            child: ListTile(
              dense: true,
              leading: CircleAvatar(
                backgroundColor: c.band == '5GHz' ? const Color(0xFFD1FAE5) : const Color(0xFFE0F2FE),
                child: Icon(
                  c.band == 'LAN' ? Icons.computer : Icons.smartphone,
                  color: c.band == '5GHz' ? const Color(0xFF047857) : const Color(0xFF0369A1),
                  size: 20,
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                  if (isNew)
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('جديد!', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFB45309))),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(c.band, style: const TextStyle(fontSize: 10, color: Color(0xFF334155))),
                  ),
                ],
              ),
              subtitle: Text(
                '${c.ipv4}  •  ${c.mac}',
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isNew)
                    IconButton(
                      icon: const Icon(Icons.check_circle_outline, size: 19, color: Color(0xFF10B981)),
                      tooltip: 'اعتماد الجهاز',
                      onPressed: () => widget.onMarkKnown(c.mac),
                    ),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 17),
                    tooltip: 'نسخ MAC',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: c.mac));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تم نسخ MAC: ${c.mac}')),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      );
    }

    if (_scanning) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_lanDevices.isEmpty) {
      return Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'اضغط «مزامنة الآن» بعد تسجيل الدخول في الراوتر لإظهار كل الأجهزة المتصلة بأسمائها ونطاقها (2.4GHz / 5GHz).',
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      children: _lanDevices.take(8).map((d) {
        final name = d.customName.isNotEmpty ? d.customName : d.vendorHint;
        return Card(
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
              d.isGateway ? Icons.router : (d.isSelf ? Icons.phone_android : Icons.devices),
              color: d.isGateway ? const Color(0xFF0284C7) : const Color(0xFF64748B),
            ),
            title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            subtitle: Text(
              '${d.ip}${d.mac.isNotEmpty ? " • ${d.mac}" : ""}',
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
            trailing: Text('${d.latencyMs}ms', style: const TextStyle(fontSize: 11, color: Color(0xFF10B981))),
          ),
        );
      }).toList(),
    );
  }

  Widget _metricTile(String title, String value, String sub, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(sub, style: TextStyle(fontSize: 9.5, color: color), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusRow(IconData icon, String title, String value, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              Text(value, style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
            ],
          ),
        ),
      ],
    );
  }
}
