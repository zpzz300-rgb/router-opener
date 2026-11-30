import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/router_models.dart';
import '../services/native_bridge.dart';

class RouterBrowserController {
  void Function(String ip, {String? autoUser, String? autoPass})? openIpCallback;
}

class RouterBrowserTab extends StatefulWidget {
  final RouterBrowserController controller;
  final List<SavedRouter> savedRouters;
  final String initialIp;

  const RouterBrowserTab({
    super.key,
    required this.controller,
    required this.savedRouters,
    required this.initialIp,
  });

  @override
  State<RouterBrowserTab> createState() => _RouterBrowserTabState();
}

class _RouterBrowserTabState extends State<RouterBrowserTab>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _ipCtrl;
  late final WebViewController _webCtrl;
  bool _loading = true;
  int _progress = 0;
  String _statusMsg = 'جاري تجهيز الاتصال بالراوتر...';
  String? _pendingAutoUser;
  String? _pendingAutoPass;

  final List<String> _quickIps = const [
    '192.168.1.1',
    '192.168.0.1',
    '192.168.1.254',
    '192.168.8.1',
    '10.0.0.1',
  ];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _ipCtrl = TextEditingController(text: widget.initialIp);

    _webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(true)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) async {
            if (mounted) {
              final title = await _webCtrl.getTitle();
              setState(() {
                _loading = false;
                _statusMsg = (title != null && title.isNotEmpty && !title.startsWith('127.0.0.1'))
                    ? 'متصل: ${_ipCtrl.text.trim()} ($title)'
                    : 'متصل بالراوتر: ${_ipCtrl.text.trim()}';
              });
            }
            if (_pendingAutoUser != null || _pendingAutoPass != null) {
              await _injectCredentials(_pendingAutoUser ?? 'admin', _pendingAutoPass ?? '');
              _pendingAutoUser = null;
              _pendingAutoPass = null;
            }
          },
          onWebResourceError: (err) {
            if (mounted && err.isForMainFrame == true) {
              setState(() {
                _loading = false;
                _statusMsg = 'تعذر تحميل الصفحة: ${err.description}';
              });
            }
          },
        ),
      )
      ..setOnJavaScriptAlertDialog((req) async {
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('تنبيه من الراوتر'),
              content: Text(req.message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('حسناً'),
                ),
              ],
            ),
          ),
        );
      })
      ..setOnJavaScriptConfirmDialog((req) async {
        if (!mounted) return false;
        final res = await showDialog<bool>(
          context: context,
          builder: (ctx) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('تأكيد'),
              content: Text(req.message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('نعم'),
                ),
              ],
            ),
          ),
        );
        return res ?? false;
      });

    widget.controller.openIpCallback = (ip, {String? autoUser, String? autoPass}) {
      _ipCtrl.text = ip;
      _pendingAutoUser = autoUser;
      _pendingAutoPass = autoPass;
      _openRouter();
    };

    _openRouter();
  }

  Future<void> _openRouter() async {
    final ip = _ipCtrl.text.trim().isEmpty ? '192.168.1.1' : _ipCtrl.text.trim();
    _ipCtrl.text = ip;
    if (mounted) {
      setState(() {
        _loading = true;
        _statusMsg = 'جاري الاتصال بالراوتر $ip ...';
      });
    }
    try {
      final proxyUrl = await NativeBridge.startProxy(ip);
      await _webCtrl.loadRequest(Uri.parse(proxyUrl));
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMsg = 'خطأ اتصال: $e';
        });
      }
    }
  }

  Future<void> _injectCredentials(String user, String pass) async {
    final uJson = jsonEncode(user);
    final pJson = jsonEncode(pass);
    final js = '''
      (function() {
        var u = document.getElementById('Frm_Username') || document.getElementById('Frm_UserName') || document.querySelector('input[type="text"], input[name*="user" i]');
        var p = document.getElementById('Frm_Password') || document.querySelector('input[type="password"]');
        if (u) { u.value = $uJson; u.dispatchEvent(new Event('change')); }
        if (p) { p.value = $pJson; p.dispatchEvent(new Event('change')); }
        return (u ? 1 : 0) + (p ? 1 : 0);
      })();
    ''';
    try {
      await _webCtrl.runJavaScript(js);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم ملء اسم الدخول وكلمة السر في الصفحة بنجاح!'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {}
  }

  void _showAutoFillPicker() {
    final currentIp = _ipCtrl.text.trim();
    final matching = widget.savedRouters.where((r) => r.ip == currentIp).toList();
    final list = matching.isNotEmpty ? matching : widget.savedRouters;

    if (list.isEmpty) {
      _injectCredentials('admin', '');
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(12),
          children: [
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'اختر بيانات الراوتر للملء التلقائي:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
            ...list.map(
              (r) => ListTile(
                leading: const Icon(Icons.router, color: Color(0xFF1565C0)),
                title: Text('${r.name} (${r.ip})'),
                subtitle: Text('المستخدم: ${r.adminUser}  •  الواي فاي: ${r.wifiSsid.isEmpty ? "-" : r.wifiSsid}'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _injectCredentials(r.adminUser, r.adminPass);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        Container(
          color: const Color(0xFFE8EEF7),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                    tooltip: 'رجوع',
                    onPressed: () async {
                      if (await _webCtrl.canGoBack()) {
                        await _webCtrl.goBack();
                      }
                    },
                  ),
                  Expanded(
                    child: TextField(
                      controller: _ipCtrl,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.url,
                      onSubmitted: (_) => _openRouter(),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(Icons.language, size: 18, color: Color(0xFF1565C0)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.blue.shade200),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ElevatedButton(
                    onPressed: _openRouter,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    child: const Text('فتح'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'تحديث الصفحة',
                    onPressed: () => _webCtrl.reload(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.key, size: 16, color: Color(0xFF6A1B9A)),
                      label: const Text('ملء تلقائي للدخول'),
                      onPressed: _showAutoFillPicker,
                    ),
                    const SizedBox(width: 6),
                    ..._quickIps.map(
                      (ip) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(ip),
                          selected: _ipCtrl.text.trim() == ip,
                          onSelected: (_) {
                            _ipCtrl.text = ip;
                            _openRouter();
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          color: Colors.blue.shade50,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text(
            _statusMsg,
            style: TextStyle(fontSize: 11, color: Colors.blue.shade900),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (_loading)
          LinearProgressIndicator(
            value: _progress > 0 && _progress < 100 ? _progress / 100.0 : null,
            minHeight: 3,
          ),
        Expanded(
          child: WebViewWidget(controller: _webCtrl),
        ),
      ],
    );
  }
}
