import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/router_models.dart';
import '../services/native_bridge.dart';
import '../widgets/qr_widget.dart';

class VaultQrTab extends StatefulWidget {
  final List<SavedRouter> routers;
  final Future<void> Function(List<SavedRouter> updated) onSaveRouters;
  final void Function(SavedRouter router) onOpenRouter;

  const VaultQrTab({
    super.key,
    required this.routers,
    required this.onSaveRouters,
    required this.onOpenRouter,
  });

  @override
  State<VaultQrTab> createState() => _VaultQrTabState();
}

class _VaultQrTabState extends State<VaultQrTab> {
  String _query = '';

  Future<void> _scanBarcodeAndAdd() async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerPage()),
    );
    if (scanned == null || scanned.isEmpty || !mounted) return;

    // Parse WIFI:T:WPA;S:MyNet;P:MyPass;; or URL / raw text
    String ssid = '';
    String wifiPass = '';
    String ip = '192.168.1.1';
    String adminPass = '';
    String notes = scanned;

    if (scanned.toUpperCase().startsWith('WIFI:')) {
      final sMatch = RegExp(r'S:([^;]+)').firstMatch(scanned);
      final pMatch = RegExp(r'P:([^;]+)').firstMatch(scanned);
      ssid = (sMatch?.group(1) ?? '').replaceAll(r'\;', ';').replaceAll(r'\:', ':');
      wifiPass = (pMatch?.group(1) ?? '').replaceAll(r'\;', ';').replaceAll(r'\:', ':');
      notes = 'ممسوح من باركود واي فاي QR';
    } else if (scanned.contains('192.168.')) {
      final ipMatch = RegExp(r'(192\.168\.\d+\.\d+)').firstMatch(scanned);
      if (ipMatch != null) ip = ipMatch.group(1)!;
    } else {
      adminPass = scanned;
    }

    _openEditDialog(
      initial: SavedRouter(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: ssid.isNotEmpty ? 'راوتر $ssid' : 'راوتر بالباركود',
        ip: ip,
        adminUser: 'admin',
        adminPass: adminPass,
        wifiSsid: ssid,
        wifiPass: wifiPass,
        notes: notes,
      ),
      isNew: true,
    );
  }

  Future<void> _openEditDialog({SavedRouter? initial, required bool isNew}) async {
    final nameCtrl = TextEditingController(text: initial?.name ?? '');
    final ipCtrl = TextEditingController(text: initial?.ip ?? '192.168.1.1');
    final brandCtrl = TextEditingController(text: initial?.brand ?? 'WE / ZTE');
    final adminUserCtrl = TextEditingController(text: initial?.adminUser ?? 'admin');
    final adminPassCtrl = TextEditingController(text: initial?.adminPass ?? '');
    final ssidCtrl = TextEditingController(text: initial?.wifiSsid ?? '');
    final wifiPassCtrl = TextEditingController(text: initial?.wifiPass ?? '');
    final clientCtrl = TextEditingController(text: initial?.clientName ?? '');
    final lineUserCtrl = TextEditingController(text: initial?.lineUser ?? '');
    final notesCtrl = TextEditingController(text: initial?.notes ?? '');

    final saved = await showDialog<SavedRouter>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(isNew ? 'إضافة راوتر وشبكة واي فاي' : 'تعديل بيانات الراوتر'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم الراوتر / المكان')),
                TextField(controller: clientCtrl, decoration: const InputDecoration(labelText: 'اسم العميل (للتجار - اختياري)')),
                TextField(controller: ipCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'عنوان IP الراوتر')),
                TextField(controller: brandCtrl, decoration: const InputDecoration(labelText: 'النوع (WE / ZTE / TP-Link)')),
                TextField(controller: adminUserCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'يوزر دخول الراوتر (admin)')),
                TextField(controller: adminPassCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'باسورد دخول الراوتر')),
                TextField(controller: ssidCtrl, decoration: const InputDecoration(labelText: 'اسم شبكة الواي فاي (SSID)')),
                TextField(controller: wifiPassCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'باسورد الواي فاي')),
                TextField(controller: lineUserCtrl, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'يوزر الخط (@tedata.net.eg)')),
                TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'ملاحظات')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                final now = DateTime.now().toIso8601String().substring(0, 10);
                Navigator.of(ctx).pop(
                  SavedRouter(
                    id: initial?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
                    name: nameCtrl.text.trim().isEmpty ? 'راوتر' : nameCtrl.text.trim(),
                    ip: ipCtrl.text.trim().isEmpty ? '192.168.1.1' : ipCtrl.text.trim(),
                    brand: brandCtrl.text.trim(),
                    adminUser: adminUserCtrl.text.trim().isEmpty ? 'admin' : adminUserCtrl.text.trim(),
                    adminPass: adminPassCtrl.text.trim(),
                    wifiSsid: ssidCtrl.text.trim(),
                    wifiPass: wifiPassCtrl.text.trim(),
                    clientName: clientCtrl.text.trim(),
                    lineUser: lineUserCtrl.text.trim(),
                    notes: notesCtrl.text.trim(),
                    updatedAt: now,
                  ),
                );
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (saved == null) return;
    final list = List<SavedRouter>.from(widget.routers);
    if (isNew) {
      list.insert(0, saved);
    } else {
      final idx = list.indexWhere((r) => r.id == saved.id);
      if (idx >= 0) {
        list[idx] = saved;
      } else {
        list.insert(0, saved);
      }
    }
    await widget.onSaveRouters(list);
  }

  void _showWifiQr(SavedRouter r) {
    final payload = r.wifiSsid.isNotEmpty ? r.toWifiQrPayload() : 'http://${r.ip}';
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('باركود الواي فاي: ${r.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QrCodeBox(data: payload, size: 210),
              const SizedBox(height: 12),
              Text('الشبكة: ${r.wifiSsid.isEmpty ? "غير مسجلة" : r.wifiSsid}', style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('الباسورد: ${r.wifiPass.isEmpty ? "-" : r.wifiPass}'),
              Text('دخول الراوتر: ${r.ip} (${r.adminUser} / ${r.adminPass})'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                NativeBridge.shareText(
                  'بيانات الواي فاي - ${r.name}\n'
                  'اسم الشبكة: ${r.wifiSsid}\n'
                  'كلمة السر: ${r.wifiPass}\n'
                  'صفحة الراوتر: ${r.ip}',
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
    final filtered = widget.routers.where((r) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return r.name.toLowerCase().contains(q) ||
          r.ip.contains(q) ||
          r.wifiSsid.toLowerCase().contains(q) ||
          r.clientName.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث باسم الراوتر أو العميل أو الشبكة أو IP...',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _openEditDialog(isNew: true),
                      icon: const Icon(Icons.add),
                      label: const Text('حفظ راوتر جديد'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _scanBarcodeAndAdd,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('دخول/حفظ بباركود'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6A1B9A),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد راوترات مطابقة للبحث'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final r = filtered[i];
                    return Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.router, color: Color(0xFF1565C0)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    r.clientName.isNotEmpty ? '${r.name} • ${r.clientName}' : r.name,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.qr_code_2, color: Color(0xFF6A1B9A)),
                                  tooltip: 'عرض باركود الواي فاي',
                                  onPressed: () => _showWifiQr(r),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _openEditDialog(initial: r, isNew: false),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () async {
                                    final list = List<SavedRouter>.from(widget.routers)..removeWhere((x) => x.id == r.id);
                                    await widget.onSaveRouters(list);
                                  },
                                ),
                              ],
                            ),
                            Text('IP: ${r.ip}  •  النوع: ${r.brand}'),
                            Text('دخول الراوتر: ${r.adminUser} / ${r.adminPass.isEmpty ? "(فارغ)" : r.adminPass}'),
                            if (r.wifiSsid.isNotEmpty || r.wifiPass.isNotEmpty)
                              Text('الواي فاي: ${r.wifiSsid}  •  كلمة السر: ${r.wifiPass}',
                                  style: const TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () => widget.onOpenRouter(r),
                                  icon: const Icon(Icons.open_in_browser, size: 16),
                                  label: const Text('فتح + ملء تلقائي'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2E7D32),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: r.wifiPass.isNotEmpty ? r.wifiPass : r.adminPass));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('تم نسخ كلمة السر!')),
                                    );
                                  },
                                  icon: const Icon(Icons.copy, size: 16),
                                  label: const Text('نسخ الباسورد'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
