import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/router_models.dart';
import '../services/native_bridge.dart';

class TradersUpgradesTab extends StatefulWidget {
  final bool isTradersEdition;
  final bool tradersModeEnabled;
  final ValueChanged<bool> onToggleTradersMode;
  final List<SavedRouter> routers;
  final Future<void> Function(List<SavedRouter> updated) onSaveRouters;
  final VoidCallback onShowAppShareQr;

  const TradersUpgradesTab({
    super.key,
    required this.isTradersEdition,
    required this.tradersModeEnabled,
    required this.onToggleTradersMode,
    required this.routers,
    required this.onSaveRouters,
    required this.onShowAppShareQr,
  });

  @override
  State<TradersUpgradesTab> createState() => _TradersUpgradesTabState();
}

class _TradersUpgradesTabState extends State<TradersUpgradesTab> {
  String _generatedPass = '';
  String _filterMode = 'all'; // all | done | roadmap

  void _generateStrongPassword() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789@#\$';
    final rnd = Random.secure();
    final pass = List.generate(12, (_) => chars[rnd.nextInt(chars.length)]).join();
    setState(() => _generatedPass = pass);
  }

  void _shareClientMessage() {
    if (widget.routers.isEmpty) return;
    SavedRouter r = widget.routers.first;
    final msg = '📡 بيانات الراوتر والواي فاي\n'
        '• المكان/العميل: ${r.name}\n'
        '• شبكة الواي فاي: ${r.wifiSsid.isEmpty ? "-" : r.wifiSsid}\n'
        '• كلمة السر: ${r.wifiPass.isEmpty ? "-" : r.wifiPass}\n'
        '• صفحة الراوتر: ${r.ip}\n\n'
        '📲 حمل تطبيق مدير الراوتر لفتح أي راوتر قديم أو جديد بضغطة زر:\n'
        '• رابط المتصفح: ${AppVersionUrls.browserDownloadPageUrl}\n'
        '• رابط GitHub: ${AppVersionUrls.releasesUrl}';
    NativeBridge.shareText(msg);
  }

  void _exportBackupJson() async {
    final jsonStr = const JsonEncoder.withIndent('  ').convert(
      widget.routers.map((e) => e.toJson()).toList(),
    );
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ النسخة الاحتياطية JSON للحافظة!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final implementedCount = kFiftyUpgrades.where((u) => u.implemented).length;
    final filtered = kFiftyUpgrades.where((u) {
      if (_filterMode == 'done') return u.implemented;
      if (_filterMode == 'roadmap') return !u.implemented;
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          color: widget.tradersModeEnabled ? const Color(0xFF4A148C) : const Color(0xFF263238),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.storefront, color: Colors.amber, size: 28),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.isTradersEdition ? 'نسخة التجار والفنيين (مفعلة دائماً)' : 'لوحة التجار والفنيين والمشاركة',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                    if (!widget.isTradersEdition)
                      Switch(
                        value: widget.tradersModeEnabled,
                        activeThumbColor: Colors.amber,
                        onChanged: widget.onToggleTradersMode,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'أدوات جاهزة لأصحاب محلات الصيانة وشبكات الإنترنت وموزعي الباقات:',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: widget.onShowAppShareQr,
                      icon: const Icon(Icons.qr_code, size: 16),
                      label: const Text('باركود ولينك إرسال التطبيق للناس'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                    ),
                    ElevatedButton.icon(
                      onPressed: _shareClientMessage,
                      icon: const Icon(Icons.share, size: 16),
                      label: const Text('رسالة تسليم للعميل (واتساب)'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _exportBackupJson,
                      icon: const Icon(Icons.backup, size: 16, color: Colors.white),
                      label: const Text('نسخ احتياطي للراوترات', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('مولّد كلمات سر قوية', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                        _generatedPass.isEmpty ? 'اضغط لتوليد كلمة سر آمنة للواي فاي' : _generatedPass,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 15, color: Color(0xFF1565C0)),
                      ),
                    ],
                  ),
                ),
                if (_generatedPass.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _generatedPass));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ كلمة السر!')));
                    },
                  ),
                ElevatedButton(onPressed: _generateStrongPassword, child: const Text('توليد')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'خطة الـ 50 تطوير وميزة (تم تنفيذ $implementedCount من أصل ${kFiftyUpgrades.length})',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            ChoiceChip(
              label: Text('الكل (${kFiftyUpgrades.length})'),
              selected: _filterMode == 'all',
              onSelected: (_) => setState(() => _filterMode = 'all'),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text('مُفعّل الآن ✅ ($implementedCount)'),
              selected: _filterMode == 'done',
              onSelected: (_) => setState(() => _filterMode = 'done'),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: Text('قادم 🚀 (${kFiftyUpgrades.length - implementedCount})'),
              selected: _filterMode == 'roadmap',
              onSelected: (_) => setState(() => _filterMode = 'roadmap'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...filtered.map(
          (item) => Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: item.implemented ? Colors.green.shade100 : Colors.blueGrey.shade100,
                child: Text(
                  '${item.number}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: item.implemented ? Colors.green.shade900 : Colors.blueGrey.shade800,
                  ),
                ),
              ),
              title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: Text('${item.category} • ${item.description}', style: const TextStyle(fontSize: 12)),
              trailing: Icon(
                item.implemented ? Icons.check_circle : Icons.upcoming_outlined,
                color: item.implemented ? Colors.green : Colors.blueGrey,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
