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
    final all = kAllHundredUpgrades;
    final implementedCount = all.where((u) => u.implemented).length;
    final filtered = all.where((u) {
      if (_filterMode == 'done') return u.implemented;
      if (_filterMode == 'roadmap') return !u.implemented;
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          elevation: 0,
          color: widget.tradersModeEnabled ? const Color(0xFFFFFBEB) : const Color(0xFFF0F9FF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: widget.tradersModeEnabled ? const Color(0xFFFDE68A) : const Color(0xFFBAE6FD),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.storefront,
                      color: widget.tradersModeEnabled ? const Color(0xFFD97706) : const Color(0xFF0284C7),
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.isTradersEdition ? 'نسخة التجار والفنيين (مفعلة دائماً)' : 'لوحة التجار والفنيين والمشاركة',
                        style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                    if (!widget.isTradersEdition)
                      Switch(
                        value: widget.tradersModeEnabled,
                        activeThumbColor: const Color(0xFFD97706),
                        onChanged: widget.onToggleTradersMode,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'أدوات جاهزة لأصحاب محلات الصيانة وشبكات الإنترنت وموزعي الباقات:',
                  style: TextStyle(color: Color(0xFF475569), fontSize: 12),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: widget.onShowAppShareQr,
                      icon: const Icon(Icons.qr_code, size: 16),
                      label: const Text('باركود ولينك إرسال التطبيق'),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
                    ),
                    ElevatedButton.icon(
                      onPressed: _shareClientMessage,
                      icon: const Icon(Icons.share, size: 16),
                      label: const Text('رسالة تسليم للعميل'),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white),
                    ),
                    OutlinedButton.icon(
                      onPressed: _exportBackupJson,
                      icon: const Icon(Icons.backup, size: 16),
                      label: const Text('نسخ احتياطي للراوترات'),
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
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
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
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 15, color: Color(0xFF0284C7)),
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
          'خطة الـ 100 تطوير وميزة (مُفعّل $implementedCount من أصل ${all.length})',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: Text('الكل (${all.length})'),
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
                label: Text('50 اقتراح جديد 🚀 (${all.length - implementedCount})'),
                selected: _filterMode == 'roadmap',
                onSelected: (_) => setState(() => _filterMode = 'roadmap'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ...filtered.map(
          (item) => Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: item.implemented ? const Color(0xFFD1FAE5) : const Color(0xFFE0F2FE),
                child: Text(
                  '${item.number}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: item.implemented ? const Color(0xFF065F46) : const Color(0xFF0369A1),
                  ),
                ),
              ),
              title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              subtitle: Text('${item.category} • ${item.description}', style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
              trailing: Icon(
                item.implemented ? Icons.check_circle : Icons.lightbulb_outline,
                color: item.implemented ? const Color(0xFF10B981) : const Color(0xFF0284C7),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
