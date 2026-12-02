import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/router_models.dart';
import 'services/native_bridge.dart';
import 'services/storage_service.dart';
import 'tabs/network_devices_tab.dart';
import 'tabs/otg_saudi_tab.dart';
import 'tabs/router_browser_tab.dart';
import 'tabs/speed_qos_tab.dart';
import 'tabs/traders_upgrades_tab.dart';
import 'tabs/vault_qr_tab.dart';
import 'widgets/qr_widget.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RouterOpenerApp());
}

class RouterOpenerApp extends StatelessWidget {
  const RouterOpenerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مدير الراوتر الذكي',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0284C7),
          brightness: Brightness.light,
          surface: const Color(0xFFF8FAFC),
        ),
        useMaterial3: true,
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: MainShell(),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;
  final RouterBrowserController _browserCtrl = RouterBrowserController();

  String _versionName = '3.0.0';
  int _versionCode = 3;
  bool _isTradersEdition = false;
  bool _tradersModeEnabled = false;
  String _initialIp = '192.168.1.1';
  bool _bootstrapped = false;

  List<SavedRouter> _savedRouters = [];

  RemoteUpdateInfo? _remoteUpdate;
  bool _updateAvailable = false;
  bool _checkingUpdate = false;
  bool _downloading = false;
  int _downloadPct = 0;
  String _readyApkPath = '';
  bool _autoPromptedInstall = false;
  StreamSubscription<UpdateProgressEvent>? _progressSub;

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _progressSub = NativeBridge.updateProgressStream.listen(_onDownloadProgress);
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final pkg = await NativeBridge.getAppInfo();
    final pkgName = pkg['packageName']?.toString() ?? '';
    final isTraders = pkgName.endsWith('.traders');
    final tradersMode = await StorageService.loadTradersMode(defaultValue: isTraders);
    final routers = await StorageService.loadRouters();
    final wifi = await NativeBridge.getWifiInfo();

    if (mounted) {
      setState(() {
        _versionName = pkg['versionName']?.toString() ?? '3.0.0';
        _versionCode = (pkg['versionCode'] as num?)?.toInt() ?? 3;
        _isTradersEdition = isTraders;
        _tradersModeEnabled = isTraders || tradersMode;
        _savedRouters = routers;
        _initialIp = wifi.gateway;
        _bootstrapped = true;
      });
    }

    _checkUpdates(autoDownload: true);
  }

  Future<void> _checkUpdates({required bool autoDownload}) async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final remote = await NativeBridge.fetchLatestRelease(isTradersEdition: _isTradersEdition);
      if (!mounted) return;
      if (remote == null) {
        setState(() => _checkingUpdate = false);
        return;
      }

      final isNewer = NativeBridge.isVersionNewer(
        remoteVer: remote.versionName,
        remoteBuild: remote.updateNumber,
        localVer: _versionName,
        localBuild: _versionCode,
      );

      setState(() {
        _checkingUpdate = false;
        _remoteUpdate = remote;
        _updateAvailable = isNewer;
      });

      if (isNewer && autoDownload && _readyApkPath.isEmpty && !_downloading) {
        _startBackgroundDownload(remote);
      }
    } catch (_) {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _startBackgroundDownload(RemoteUpdateInfo info) async {
    setState(() {
      _downloading = true;
      _downloadPct = 0;
    });
    final prefix = _isTradersEdition ? 'RouterOpener-Traders' : 'RouterOpener';
    await NativeBridge.downloadUpdate(info.apkUrl, '$prefix-v${info.versionName}.apk');
  }

  void _onDownloadProgress(UpdateProgressEvent ev) {
    if (!mounted) return;
    if (ev.status == 'downloading') {
      setState(() {
        _downloading = true;
        _downloadPct = ev.percent;
      });
    } else if (ev.status == 'ready') {
      setState(() {
        _downloading = false;
        _downloadPct = 100;
        _readyApkPath = ev.filePath;
        _updateAvailable = true;
      });
      if (!_autoPromptedInstall && ev.filePath.isNotEmpty) {
        _autoPromptedInstall = true;
        NativeBridge.installApk(ev.filePath);
      }
    } else if (ev.status == 'error') {
      setState(() => _downloading = false);
    }
  }

  void _handleUpdateAction() {
    if (_readyApkPath.isNotEmpty) {
      NativeBridge.installApk(_readyApkPath);
      return;
    }
    if (_downloading) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('جاري تحميل التحديث في الخلفية ($_downloadPct%)...')),
      );
      return;
    }
    if (_updateAvailable && _remoteUpdate != null) {
      _startBackgroundDownload(_remoteUpdate!);
      return;
    }
    _checkUpdates(autoDownload: true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('جاري فحص التحديثات من GitHub...')),
    );
  }

  void _showShareAndQrDialog() {
    final directApkUrl = _remoteUpdate?.apkUrl ??
        (_isTradersEdition
            ? '${AppVersionUrls.repoUrl}/releases/download/v$_versionName/RouterOpener-Traders-v$_versionName.apk'
            : '${AppVersionUrls.repoUrl}/releases/download/v$_versionName/RouterOpener-v$_versionName.apk');

    final msg = '📡 تطبيق مدير الراوتر الذكي (v$_versionName - تحديث #$_versionCode)\n'
        'واجهة فاتحة حديثة + فتح جميع الراوترات + كابل OTG + رواتر السعودية + قياس سرعة بالمنبه والتحليل الذكي!\n\n'
        '🌐 رابط المتصفح للتحميل:\n${AppVersionUrls.browserDownloadPageUrl}\n\n'
        '🐙 رابط GitHub:\n${AppVersionUrls.releasesUrl}';

    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('رابط التحديث وباركود المشاركة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'الإصدار الحالي: v$_versionName • تحديث #$_versionCode',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0284C7)),
                ),
                const SizedBox(height: 10),
                const QrCodeBox(data: AppVersionUrls.browserDownloadPageUrl, size: 190),
                const SizedBox(height: 10),
                _linkBox('لينك المتصفح (للناس):', AppVersionUrls.browserDownloadPageUrl),
                const SizedBox(height: 6),
                _linkBox('لينك GitHub:', AppVersionUrls.repoUrl),
                const SizedBox(height: 6),
                _linkBox('تحميل مباشر APK:', directApkUrl),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => NativeBridge.shareText(msg), child: const Text('إرسال في رسالة')),
            TextButton(onPressed: () => NativeBridge.openUrl(AppVersionUrls.browserDownloadPageUrl), child: const Text('فتح المتصفح')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إغلاق')),
          ],
        ),
      ),
    );
  }

  Widget _linkBox(String label, String url) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                Text(url, style: const TextStyle(fontSize: 11, color: Color(0xFF0284C7)), maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الرابط!')));
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_bootstrapped) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.white,
        shape: const Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
        titleSpacing: 10,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _tradersModeEnabled ? const Color(0xFFFEF3C7) : const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                _tradersModeEnabled ? Icons.storefront : Icons.router,
                color: _tradersModeEnabled ? const Color(0xFFD97706) : const Color(0xFF0284C7),
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _tradersModeEnabled ? 'مدير الراوتر • التجار' : 'مدير الراوتر الذكي',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  Text(
                    'v$_versionName • تحديث #$_versionCode',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: InkWell(
              onTap: _handleUpdateAction,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _readyApkPath.isNotEmpty
                      ? const Color(0xFF10B981)
                      : _updateAvailable
                          ? const Color(0xFFFEF2F2)
                          : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _updateAvailable ? const Color(0xFFEF4444) : const Color(0xFFCBD5E1),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_updateAvailable) ...[
                      Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Color(0xFFEF4444),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      _readyApkPath.isNotEmpty
                          ? 'تثبيت'
                          : _downloading
                              ? '$_downloadPct%'
                              : _updateAvailable
                                  ? 'حدث'
                                  : _checkingUpdate
                                      ? 'فحص...'
                                      : 'محدّث ✓',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _readyApkPath.isNotEmpty
                            ? Colors.white
                            : _updateAvailable
                                ? const Color(0xFFB91C1C)
                                : const Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_2, color: Color(0xFF0284C7)),
            tooltip: 'رابط التحديث والباركود',
            onPressed: _showShareAndQrDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_downloading)
            LinearProgressIndicator(
              value: _downloadPct > 0 ? _downloadPct / 100.0 : null,
              backgroundColor: const Color(0xFFFEE2E2),
              color: const Color(0xFFEF4444),
              minHeight: 4,
            ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                RouterBrowserTab(
                  controller: _browserCtrl,
                  savedRouters: _savedRouters,
                  initialIp: _initialIp,
                ),
                NetworkDevicesTab(
                  onJumpToRouter: () => setState(() => _tabIndex = 0),
                ),
                SpeedQosTab(
                  onOpenRouterForQos: () => setState(() => _tabIndex = 0),
                ),
                OtgSaudiTab(
                  onOpenIpInBrowser: (ip) {
                    setState(() => _tabIndex = 0);
                    _browserCtrl.openIpCallback?.call(ip);
                  },
                ),
                VaultQrTab(
                  routers: _savedRouters,
                  onSaveRouters: (updated) async {
                    await StorageService.saveRouters(updated);
                    setState(() => _savedRouters = updated);
                  },
                  onOpenRouter: (r) {
                    setState(() => _tabIndex = 0);
                    _browserCtrl.openIpCallback?.call(
                      r.ip,
                      autoUser: r.adminUser,
                      autoPass: r.adminPass,
                    );
                  },
                ),
                TradersUpgradesTab(
                  isTradersEdition: _isTradersEdition,
                  tradersModeEnabled: _tradersModeEnabled,
                  onToggleTradersMode: (v) async {
                    await StorageService.saveTradersMode(v);
                    setState(() => _tradersModeEnabled = v);
                  },
                  routers: _savedRouters,
                  onSaveRouters: (updated) async {
                    await StorageService.saveRouters(updated);
                    setState(() => _savedRouters = updated);
                  },
                  onShowAppShareQr: _showShareAndQrDialog,
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE0F2FE),
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.router_outlined), selectedIcon: Icon(Icons.router, color: Color(0xFF0284C7)), label: 'الراوتر'),
          NavigationDestination(icon: Icon(Icons.devices_outlined), selectedIcon: Icon(Icons.devices, color: Color(0xFF0284C7)), label: 'المتصلين'),
          NavigationDestination(icon: Icon(Icons.speed_outlined), selectedIcon: Icon(Icons.speed, color: Color(0xFF0284C7)), label: 'السرعة'),
          NavigationDestination(icon: Icon(Icons.usb_outlined), selectedIcon: Icon(Icons.usb, color: Color(0xFF0284C7)), label: 'OTG'),
          NavigationDestination(icon: Icon(Icons.qr_code_scanner), selectedIcon: Icon(Icons.qr_code_scanner, color: Color(0xFF0284C7)), label: 'الخزنة'),
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront, color: Color(0xFFD97706)), label: 'التجار و100'),
        ],
      ),
    );
  }
}
