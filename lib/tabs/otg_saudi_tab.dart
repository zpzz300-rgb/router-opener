import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/native_bridge.dart';

class OtgSaudiTab extends StatefulWidget {
  final void Function(String ip) onOpenIpInBrowser;
  const OtgSaudiTab({super.key, required this.onOpenIpInBrowser});

  @override
  State<OtgSaudiTab> createState() => _OtgSaudiTabState();
}

class _OtgSaudiTabState extends State<OtgSaudiTab> {
  final TextEditingController _hostCtrl = TextEditingController(text: '192.168.8.1');
  final TextEditingController _atCtrl = TextEditingController(text: 'ATI');
  final TextEditingController _unlockPinCtrl = TextEditingController();

  List<UsbOtgDevice> _usbDevices = [];
  Map<String, dynamic>? _deepInfo;
  String _connType = 'Wi-Fi';
  String _gateway = '192.168.1.1';
  String _atOutput = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  Future<void> _refreshAll() async {
    setState(() => _busy = true);
    try {
      final net = await NativeBridge.getWifiInfo();
      final usb = await NativeBridge.listUsbOtg();
      _connType = net.connType;
      _gateway = net.gateway;
      _hostCtrl.text = net.gateway;
      final deep = await NativeBridge.inspectRouterDeep(net.gateway);
      if (mounted) {
        setState(() {
          _usbDevices = usb;
          _deepInfo = deep;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _probeCustomHost() async {
    final ip = _hostCtrl.text.trim().isEmpty ? '192.168.8.1' : _hostCtrl.text.trim();
    setState(() => _busy = true);
    try {
      final deep = await NativeBridge.inspectRouterDeep(ip);
      if (mounted) setState(() => _deepInfo = deep);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendAt(UsbOtgDevice dev, String cmd) async {
    setState(() => _atOutput = 'جاري إرسال الأمر $cmd عبر OTG...');
    final res = await NativeBridge.sendUsbAtCommand(dev.deviceName, cmd);
    if (mounted) setState(() => _atOutput = res);
  }

  void _copyFullReport() {
    final report = {
      'connectionType': _connType,
      'gateway': _gateway,
      'usbDevices': _usbDevices
          .map((d) => {
                'vid': d.vendorId,
                'pid': d.productId,
                'vendorGuess': d.vendorGuess,
                'product': d.product,
                'manufacturer': d.manufacturer,
                'hasSerial': d.hasSerial,
                'hasEthernet': d.hasEthernet,
              })
          .toList(),
      'routerDeepInfo': _deepInfo ?? {},
      'lastAtResponse': _atOutput,
    };
    final text = '📡 تقرير فحص الراوتر (لإرساله للمساعد):\n'
        '```json\n${const JsonEncoder.withIndent('  ').convert(report)}\n```';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ تقرير الراوتر بالكامل — الصقه لي هنا فوراً!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = _deepInfo ?? {};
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
                Row(
                  children: [
                    const Icon(Icons.usb, color: Color(0xFF0284C7)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'فاحص كابل OTG والراوترات الحديثة (${_usbDevices.length} جهاز USB)',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                    IconButton(
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.refresh, color: Color(0xFF0284C7)),
                      onPressed: _busy ? null : _refreshAll,
                    ),
                  ],
                ),
                Text('مسار الاتصال النشط: $_connType  •  البوابة: $_gateway',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                const SizedBox(height: 8),
                if (_usbDevices.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Text(
                      'لا يوجد جهاز USB متصل عبر كابل OTG حالياً.\nعند توصيل محول OTG-to-LAN أو راوتر USB سيتم قراءة بياناته وفتح لوحته تلقائياً.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  )
                else
                  ..._usbDevices.map((d) => Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F9FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBAE6FD)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${d.vendorGuess} (${d.vendorId}:${d.productId})',
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            if (d.product.isNotEmpty) Text('المنتج: ${d.product} (${d.manufacturer})', style: const TextStyle(fontSize: 12)),
                            Text('منفذ AT/Serial: ${d.hasSerial ? "نعم ✅" : "غير ظاهر"}  •  شبكة OTG: ${d.hasEthernet ? "نعم ✅" : "لا"}',
                                style: const TextStyle(fontSize: 12)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: [
                                if (!d.hasPermission)
                                  OutlinedButton(
                                    onPressed: () => NativeBridge.requestUsbPermission(d.deviceName),
                                    child: const Text('منح صلاحية USB'),
                                  ),
                                ElevatedButton(
                                  onPressed: () => _sendAt(d, 'ATI'),
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
                                  child: const Text('فحص ATI'),
                                ),
                                ElevatedButton(
                                  onPressed: () => _sendAt(d, 'AT^CARDLOCK?'),
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.black),
                                  child: const Text('فحص قفل الشريحة'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )),
                if (_usbDevices.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _atCtrl,
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: 'أمر AT مخصص',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton(
                        onPressed: () => _sendAt(_usbDevices.first, _atCtrl.text),
                        child: const Text('إرسال'),
                      ),
                    ],
                  ),
                ],
                if (_atOutput.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)),
                    child: SelectableText(_atOutput, style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
                  ),
                ],
              ],
            ),
          ),
        ),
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
                const Text('🔍 قراءة بيانات الراوتر والإصدار والتحديثات',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _hostCtrl,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: 'عنوان الراوتر (192.168.8.1 للسعودي/هواوي)',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    ElevatedButton(
                      onPressed: _busy ? null : _probeCustomHost,
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
                      child: const Text('قراءة'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: ['192.168.8.1', '192.168.1.1', '192.168.0.1', '192.168.100.1']
                      .map((ip) => ActionChip(
                            label: Text(ip),
                            onPressed: () {
                              _hostCtrl.text = ip;
                              _probeCustomHost();
                            },
                          ))
                      .toList(),
                ),
                const SizedBox(height: 10),
                _kv('حالة الاتصال', info['reachable'] == true ? 'متصل ✅ (${info['protocol']})' : 'غير متصل بالراوتر المحدد'),
                _kv('النوع / الشركة', '${info['brand'] ?? '-'}'),
                if ((info['model']?.toString() ?? '').isNotEmpty) _kv('الموديل', '${info['model']}'),
                if ((info['softwareVersion']?.toString() ?? '').isNotEmpty) _kv('إصدار السوفت وير', '${info['softwareVersion']}'),
                if ((info['hardwareVersion']?.toString() ?? '').isNotEmpty) _kv('إصدار الهاردوير', '${info['hardwareVersion']}'),
                if ((info['updateStatus']?.toString() ?? '').isNotEmpty) _kv('حالة التحديث', '${info['updateStatus']}'),
                if ((info['operator']?.toString() ?? '').isNotEmpty) _kv('الشبكة / الشريحة', '${info['operator']}'),
                if ((info['simStatus']?.toString() ?? '').isNotEmpty) _kv('حالة الشريحة', '${info['simStatus']}'),
                if ((info['simLockStatus']?.toString() ?? '').isNotEmpty) _kv('قفل الشفرة', '${info['simLockStatus']}'),
                if ((info['signalInfo']?.toString() ?? '').isNotEmpty) _kv('إشارة 4G/5G', '${info['signalInfo']}'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _copyFullReport,
                        icon: const Icon(Icons.copy_all, size: 18),
                        label: const Text('نسخ التقرير للمساعد'),
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.black),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => widget.onOpenIpInBrowser(_hostCtrl.text.trim()),
                        icon: const Icon(Icons.open_in_browser, size: 18),
                        label: const Text('فتح الإعدادات'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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
                const Text('🇸🇦🇪🇬 دليل وأدوات رواتر السعودية لتشغيل الشرائح المصرية',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 6),
                const Text(
                  '1) إذا كان الراوتر السعودي (STC / Mobily / Zain) مفكوك الشفرة مسبقاً، لن يعمل على الشريحة المصرية إلا بعد إضافة نقطة الوصول (APN) يدوياً من صفحة الراوتر:\n'
                  '2) إذا كان الراوتر مقفولاً على شريحة سعودية ويطلب كود NCK/SIM Unlock PIN: يمكنك إدخاله في صفحة الراوتر مباشرة أو إرسال أمر AT^CARDLOCK عبر OTG لو يدعم المنفذ التسلسلي.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.5),
                ),
                const SizedBox(height: 8),
                if (_usbDevices.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _unlockPinCtrl,
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: 'كود فك الشفرة (NCK / 8 أو 16 رقم)',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton(
                        onPressed: () {
                          final pin = _unlockPinCtrl.text.trim();
                          if (pin.isNotEmpty) {
                            _sendAt(_usbDevices.first, 'AT^CARDLOCK="$pin"');
                          }
                        },
                        child: const Text('تطبيق'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _apnChip('WE مصر', 'internet.te.eg'),
                    _apnChip('Vodafone', 'internet.vodafone.net'),
                    _apnChip('Orange', 'mobinilweb'),
                    _apnChip('Etisalat', 'etisalat'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text('$k: ', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF475569))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)))),
        ],
      ),
    );
  }

  Widget _apnChip(String carrier, String apn) {
    return ActionChip(
      avatar: const Icon(Icons.copy, size: 15, color: Color(0xFF0284C7)),
      label: Text('$carrier: $apn', style: const TextStyle(fontSize: 12)),
      onPressed: () {
        Clipboard.setData(ClipboardData(text: apn));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم نسخ APN ($apn) لـ $carrier!')),
        );
      },
    );
  }
}
