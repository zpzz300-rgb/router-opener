import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/router_models.dart';
import '../services/native_bridge.dart';
import '../services/storage_service.dart';

class NetworkDevicesTab extends StatefulWidget {
  final VoidCallback onJumpToRouter;
  final RouterLiveSnapshot? snapshot;
  const NetworkDevicesTab({super.key, required this.onJumpToRouter, this.snapshot});

  @override
  State<NetworkDevicesTab> createState() => _NetworkDevicesTabState();
}

class _NetworkDevicesTabState extends State<NetworkDevicesTab> {
  WifiStatusInfo? _wifi;
  List<NetworkDevice> _devices = [];
  Map<String, String> _nicknames = {};
  List<BlockedEntry> _blockedList = [];
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    final wifi = await NativeBridge.getWifiInfo();
    final nicks = await StorageService.loadNicknames();
    final blocked = await StorageService.loadBlocked();
    if (mounted) {
      setState(() {
        _wifi = wifi;
        _nicknames = nicks;
        _blockedList = blocked;
      });
    }
    _scanNow();
  }

  Future<void> _scanNow() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    try {
      final wifi = await NativeBridge.getWifiInfo();
      final scanned = await NativeBridge.scanDevices(wifi.gateway, wifi.selfIp, _nicknames);
      final routerClients = widget.snapshot?.clients ?? const <RouterClientInfo>[];

      // Enrich scanned devices with real names & MACs from the router's own table
      final merged = <NetworkDevice>[];
      final seenIps = <String>{};
      final seenMacs = <String>{};

      for (final d in scanned) {
        RouterClientInfo? match;
        for (final rc in routerClients) {
          if (rc.ipv4.isNotEmpty && rc.ipv4 == d.ip) {
            match = rc;
            break;
          }
          if (rc.mac.isNotEmpty && d.mac.isNotEmpty && rc.mac.toUpperCase() == d.mac.toUpperCase()) {
            match = rc;
            break;
          }
        }
        final mac = d.mac.isNotEmpty ? d.mac : (match?.mac ?? '');
        final realName = (match != null && match.name.isNotEmpty && match.name != 'جهاز متصل')
            ? match.name
            : d.hostname;
        final custom = _nicknames[mac] ?? _nicknames[d.ip] ?? d.customName;
        merged.add(NetworkDevice(
          ip: d.ip,
          mac: mac,
          hostname: realName,
          latencyMs: d.latencyMs,
          isGateway: d.isGateway,
          isSelf: d.isSelf,
          customName: custom,
        ));
        seenIps.add(d.ip);
        if (mac.isNotEmpty) seenMacs.add(mac.toUpperCase());
      }

      // Add any real router clients missed by ping sweep
      for (final rc in routerClients) {
        if (seenIps.contains(rc.ipv4) || (rc.mac.isNotEmpty && seenMacs.contains(rc.mac.toUpperCase()))) {
          continue;
        }
        merged.add(NetworkDevice(
          ip: rc.ipv4,
          mac: rc.mac,
          hostname: rc.name,
          latencyMs: 1,
          isGateway: rc.ipv4 == wifi.gateway,
          isSelf: rc.ipv4 == wifi.selfIp,
          customName: _nicknames[rc.mac] ?? _nicknames[rc.ipv4] ?? '',
        ));
      }

      if (mounted) {
        setState(() {
          _wifi = wifi;
          _devices = merged;
        });
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _renameDevice(NetworkDevice dev) async {
    final ctrl = TextEditingController(text: dev.customName.isNotEmpty ? dev.customName : dev.vendorHint);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('تسمية الجهاز (${dev.ip})'),
          content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(
              labelText: 'الاسم (مثال: موبايل أحمد / شاشة)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (res != null && res.isNotEmpty) {
      final key = dev.mac.isNotEmpty ? dev.mac : dev.ip;
      _nicknames[key] = res;
      _nicknames[dev.ip] = res;
      await StorageService.saveNicknames(_nicknames);
      _scanNow();
    }
  }

  Future<void> _addToBlockList(NetworkDevice dev) async {
    final idStr = dev.mac.isNotEmpty ? dev.mac : dev.ip;
    await Clipboard.setData(ClipboardData(text: idStr));

    final now = DateTime.now();
    final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final entry = BlockedEntry(
      mac: dev.mac.isNotEmpty ? dev.mac : 'غير ظاهر من الأندرويد',
      ip: dev.ip,
      label: dev.customName.isNotEmpty ? dev.customName : dev.vendorHint,
      blockedAt: dateStr,
    );
    if (!_blockedList.any((b) => b.ip == dev.ip && b.mac == entry.mac)) {
      _blockedList.insert(0, entry);
      await StorageService.saveBlocked(_blockedList);
      setState(() {});
    }

    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حظر الجهاز من الراوتر'),
          content: Text(
            'تم نسخ بيانات الجهاز ($idStr) وتسجيله في قائمة المحظورين.\n\n'
            'لإتمام الحظر النهائي داخل راوترات WE / ZTE:\n'
            '1) افتح تبويب "الراوتر" وسجل الدخول بـ admin.\n'
            '2) ادخل على Network ⬅ WLAN ⬅ Access Control List.\n'
            '3) اختر Block ثم الصق عنوان الـ MAC واضغط Add.\n\n'
            '(ملاحظة: في أندرويد الحديث 11+ قد يخفي النظام عنوان MAC في الفحص العادي، وتستطيع رؤيته مباشرة من قائمة DHCP / Associated Devices داخل صفحة الراوتر نفسها).',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إغلاق')),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                widget.onJumpToRouter();
              },
              child: const Text('افتح صفحة الراوتر الآن'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wifi = _wifi;
    return RefreshIndicator(
      onRefresh: _scanNow,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            elevation: 0,
            color: const Color(0xFFF0F9FF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFBAE6FD)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.wifi, color: Color(0xFF0284C7)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'الشبكة (${wifi?.connType ?? "Wi-Fi"}): ${wifi?.ssid ?? "-"}',
                          style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _scanning ? null : _scanNow,
                        icon: _scanning
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.radar, size: 18),
                        label: Text(_scanning ? 'فحص...' : 'فحص الشبكة'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      _chipInfo('البوابة: ${wifi?.gateway ?? "-"}'),
                      _chipInfo('هاتفك: ${wifi?.selfIp.isNotEmpty == true ? wifi!.selfIp : "-"}'),
                      _chipInfo('الإشارة: ${wifi?.rssi ?? 0} dBm'),
                      _chipInfo('الربط: ${wifi?.linkSpeedMbps ?? 0} Mbps'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'الأجهزة النشطة المكتشفة (${_devices.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: widget.onJumpToRouter,
                icon: const Icon(Icons.block, size: 18, color: Colors.red),
                label: const Text('صفحة حظر الراوتر'),
              ),
            ],
          ),
          if (_scanning && _devices.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          ..._devices.map((dev) {
            final title = dev.customName.isNotEmpty ? dev.customName : dev.vendorHint;
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: dev.isGateway
                      ? Colors.blue.shade100
                      : dev.isSelf
                          ? Colors.green.shade100
                          : Colors.orange.shade100,
                  child: Icon(
                    dev.isGateway
                        ? Icons.router
                        : dev.isSelf
                            ? Icons.smartphone
                            : Icons.devices,
                    color: dev.isGateway
                        ? Colors.blue.shade800
                        : dev.isSelf
                            ? Colors.green.shade800
                            : Colors.deepOrange,
                  ),
                ),
                title: Text('$title  (${dev.ip})', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  'MAC: ${dev.mac.isNotEmpty ? dev.mac : "راجع الراوتر"}  •  استجابة: ${dev.latencyMs}ms',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (val) {
                    if (val == 'rename') _renameDevice(dev);
                    if (val == 'block') _addToBlockList(dev);
                    if (val == 'copy') {
                      Clipboard.setData(ClipboardData(text: dev.mac.isNotEmpty ? dev.mac : dev.ip));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم النسخ!')),
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'rename', child: Text('تسمية الجهاز')),
                    const PopupMenuItem(value: 'copy', child: Text('نسخ IP / MAC')),
                    if (!dev.isGateway && !dev.isSelf)
                      const PopupMenuItem(
                        value: 'block',
                        child: Text('حظر من الشبكة ⛔', style: TextStyle(color: Colors.red)),
                      ),
                  ],
                ),
              ),
            );
          }),
          if (_blockedList.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('سجل الأجهزة المحظورة / المراقبة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 6),
            ..._blockedList.asMap().entries.map((entry) {
              final idx = entry.key;
              final b = entry.value;
              return Card(
                color: Colors.red.shade50,
                child: ListTile(
                  leading: const Icon(Icons.block, color: Colors.red),
                  title: Text('${b.label} (${b.ip})'),
                  subtitle: Text('MAC: ${b.mac}  •  بتاريخ: ${b.blockedAt}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () async {
                      _blockedList.removeAt(idx);
                      await StorageService.saveBlocked(_blockedList);
                      setState(() {});
                    },
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _chipInfo(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: Text(text, style: const TextStyle(color: Color(0xFF0369A1), fontSize: 12, fontWeight: FontWeight.w500)),
    );
  }
}
