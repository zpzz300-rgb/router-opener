import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/router_models.dart';
import '../services/native_bridge.dart';
import '../services/zte_extractor_js.dart';

class RouterBrowserController {
  void Function(String ip, {String? autoUser, String? autoPass, bool autoSubmit})? openIpCallback;
  Future<void> Function()? syncAllCallback;
  Future<void> Function(String action, String payload)? runActionCallback;
}

class RouterBrowserTab extends StatefulWidget {
  final RouterBrowserController controller;
  final List<SavedRouter> savedRouters;
  final String initialIp;
  final void Function(Map<String, dynamic> partial, String routerIp)? onMonitorData;
  final VoidCallback? onJumpToDashboard;

  const RouterBrowserTab({
    super.key,
    required this.controller,
    required this.savedRouters,
    required this.initialIp,
    this.onMonitorData,
    this.onJumpToDashboard,
  });

  @override
  State<RouterBrowserTab> createState() => _RouterBrowserTabState();
}

class _RouterBrowserTabState extends State<RouterBrowserTab>
    with AutomaticKeepAliveClientMixin {
  late final TextEditingController _ipCtrl;
  WebViewController? _webCtrl;
  bool _loading = true;
  int _progress = 0;
  String _statusMsg = 'جاري تجهيز الاتصال بالراوتر...';
  String? _pendingAutoUser;
  String? _pendingAutoPass;
  bool _pendingAutoSubmit = false;
  bool _syncing = false;
  String _lastProxyUrl = 'http://127.0.0.1:8888/';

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

    if (!Platform.isWindows) {
      _webCtrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..enableZoom(true)
        ..addJavaScriptChannel(
          'RouterMonitor',
          onMessageReceived: (msg) {
            try {
              final decoded = jsonDecode(msg.message);
              if (decoded is Map) {
                widget.onMonitorData?.call(
                  Map<String, dynamic>.from(decoded),
                  _ipCtrl.text.trim().isEmpty ? '192.168.1.1' : _ipCtrl.text.trim(),
                );
              }
            } catch (_) {}
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (p) {
              if (mounted) setState(() => _progress = p);
            },
            onPageStarted: (_) {
              if (mounted) setState(() => _loading = true);
            },
            onPageFinished: (_) async {
              if (mounted && _webCtrl != null) {
                final title = await _webCtrl!.getTitle();
                setState(() {
                  _loading = false;
                  _statusMsg = (title != null && title.isNotEmpty && !title.startsWith('127.0.0.1'))
                      ? 'متصل: ${_ipCtrl.text.trim()} ($title)'
                      : 'متصل بالراوتر: ${_ipCtrl.text.trim()}';
                });
              }
              if (_pendingAutoUser != null || _pendingAutoPass != null) {
                await _injectCredentials(
                  _pendingAutoUser ?? 'admin',
                  _pendingAutoPass ?? '',
                  autoSubmit: _pendingAutoSubmit,
                );
                _pendingAutoUser = null;
                _pendingAutoPass = null;
                _pendingAutoSubmit = false;
              }
              // Auto-scrape visible status into the live monitor dashboard
              await _scrapeCurrentPage();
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
    }

    widget.controller.openIpCallback = (ip, {String? autoUser, String? autoPass, bool autoSubmit = false}) {
      _ipCtrl.text = ip;
      _pendingAutoUser = autoUser;
      _pendingAutoPass = autoPass;
      _pendingAutoSubmit = autoSubmit;
      _openRouter();
    };

    widget.controller.syncAllCallback = _syncAllRouterPages;
    widget.controller.runActionCallback = _runControlAction;

    _openRouter();
  }

  Future<void> _runControlAction(String action, String payload) async {
    if (_webCtrl == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('افتح صفحة الراوتر على الموبايل لتطبيق الإعدادات مباشرة.')),
        );
      }
      return;
    }
    try {
      if (action == 'open_ssid') {
        await _webCtrl!.runJavaScript(ZteExtractorJs.openSsidConfigJs(payload));
      } else if (action == 'open_acl') {
        await _webCtrl!.runJavaScript(ZteExtractorJs.openMacFilterJs());
      } else if (action == 'open_qos') {
        await _webCtrl!.runJavaScript(ZteExtractorJs.openQosJs());
      }
    } catch (_) {}
  }

  Future<void> _scrapeCurrentPage() async {
    if (_webCtrl == null) return;
    try {
      await _webCtrl!.runJavaScript(ZteExtractorJs.scrapeCurrentPage);
    } catch (_) {}
  }

  Future<void> _clickRouterMenu(String label) async {
    if (_webCtrl == null) return;
    try {
      await _webCtrl!.runJavaScript(ZteExtractorJs.clickMenuByText(label));
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await _scrapeCurrentPage();
    } catch (_) {}
  }

  Future<void> _syncAllRouterPages() async {
    if (_webCtrl == null || _syncing) {
      if (_webCtrl == null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ميزة السحب التلقائي تعمل داخل متصفح الموبايل بعد تسجيل الدخول.')),
        );
      }
      return;
    }
    setState(() {
      _syncing = true;
      _statusMsg = 'جاري سحب بيانات الخط والواي فاي والمتصلين...';
    });
    try {
      await _scrapeCurrentPage();
      await _clickRouterMenu('Internet');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await _scrapeCurrentPage();
      await _clickRouterMenu('Security');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await _scrapeCurrentPage();
      await _clickRouterMenu('Local Network');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await _clickRouterMenu('WLAN Client Status');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await _scrapeCurrentPage();
      await _clickRouterMenu('Management & Diagnosis');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await _scrapeCurrentPage();
      if (mounted) {
        setState(() => _statusMsg = 'تم تحديث بيانات المراقبة بنجاح!');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم سحب كل بيانات الراوتر وتحديث لوحة المراقبة!')),
        );
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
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
      _lastProxyUrl = proxyUrl;
      if (_webCtrl != null) {
        await _webCtrl!.loadRequest(Uri.parse(proxyUrl));
      } else {
        if (mounted) {
          setState(() {
            _loading = false;
            _statusMsg = 'جاهز للفتح على الكمبيوتر ($ip) عبر $proxyUrl';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMsg = 'خطأ اتصال: $e';
        });
      }
    }
  }

  Future<void> _injectCredentials(String user, String pass, {bool autoSubmit = false}) async {
    if (_webCtrl == null) {
      await Clipboard.setData(ClipboardData(text: pass));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('المستخدم: $user — تم نسخ كلمة السر للحافظة!')),
        );
      }
      return;
    }
    final uJson = jsonEncode(user);
    final pJson = jsonEncode(pass);
    final doSubmit = autoSubmit && pass.isNotEmpty ? 'true' : 'false';
    final js = '''
      (function() {
        var u = document.getElementById('Frm_Username') || document.getElementById('Frm_UserName') || document.querySelector('input[type="text"], input[name*="user" i]');
        var p = document.getElementById('Frm_Password') || document.querySelector('input[type="password"]');
        if (u) { u.value = $uJson; u.dispatchEvent(new Event('change')); }
        if (p) { p.value = $pJson; p.dispatchEvent(new Event('change')); }
        if ($doSubmit && u && p) {
          var btn = document.getElementById('LoginId') || document.querySelector('input[type="submit"], button[type="submit"], button');
          if (btn) { setTimeout(function() { btn.click(); }, 250); }
        }
        return (u ? 1 : 0) + (p ? 1 : 0);
      })();
    ''';
    try {
      await _webCtrl!.runJavaScript(js);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(autoSubmit && pass.isNotEmpty
                ? 'جاري تسجيل الدخول تلقائياً...'
                : 'تم ملء اسم الدخول وكلمة السر في الصفحة بنجاح!'),
            duration: const Duration(seconds: 2),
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
          color: const Color(0xFFF1F5F9),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                    tooltip: 'رجوع',
                    onPressed: () async {
                      if (_webCtrl != null && await _webCtrl!.canGoBack()) {
                        await _webCtrl!.goBack();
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
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    child: const Text('فتح'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'تحديث الصفحة',
                    onPressed: () => _webCtrl != null ? _webCtrl!.reload() : _openRouter(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ActionChip(
                      avatar: _syncing
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.sync, size: 16, color: Color(0xFF0284C7)),
                      label: const Text('سحب للمراقبة'),
                      onPressed: _syncing
                          ? null
                          : () async {
                              await _syncAllRouterPages();
                              widget.onJumpToDashboard?.call();
                            },
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.key, size: 16, color: Color(0xFF6A1B9A)),
                      label: const Text('دخول تلقائي'),
                      onPressed: _showAutoFillPicker,
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.speed, size: 16, color: Color(0xFF10B981)),
                      label: const Text('DSL'),
                      onPressed: () => _clickRouterMenu('Internet'),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.wifi, size: 16, color: Color(0xFF0284C7)),
                      label: const Text('الواي فاي'),
                      onPressed: () => _clickRouterMenu('Local Network'),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.security, size: 16, color: Color(0xFFD97706)),
                      label: const Text('الأمان'),
                      onPressed: () => _clickRouterMenu('Security'),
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
          child: _webCtrl != null
              ? WebViewWidget(controller: _webCtrl!)
              : Center(
                  child: Card(
                    elevation: 0,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.router, size: 56, color: Color(0xFF0284C7)),
                          const SizedBox(height: 12),
                          Text(
                            'صفحة الراوتر (${_ipCtrl.text.trim()}) جاهزة على الكمبيوتر عبر المترجم الذكي',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'يدعم الراوترات القديمة (TLS 1.0) والحديثة بدون أخطاء المتصفح',
                            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () async {
                              await _openRouter();
                              await NativeBridge.openUrl(_lastProxyUrl);
                            },
                            icon: const Icon(Icons.open_in_browser),
                            label: const Text('فتح شاشة الراوتر الآن'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0284C7),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
