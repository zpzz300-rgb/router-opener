import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/router_models.dart';
import 'services/native_bridge.dart';
import 'services/storage_service.dart';
import 'tabs/network_devices_tab.dart';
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
      title: 'مدير الراوتر',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1565C0),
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

  String _versionName = '2.0.0';
  int _versionCode = 2;
  bool _isTradersEdition = false;
  bool _tradersModeEnabled = false;
  String _initialIp = '192.168.1.1';
  bool _bootstrapped = false;

  List<SavedRouter> _savedRouters = [];

  // Update state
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
        _versionName = pkg['versionName']?.toString() ?? '2.0.0';
        _versionCode = (pkg['versionCode'] as num?)?.toInt() ?? 2;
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

    final msg = '📡 تطبيق مدير الراوتر (v$_versionName - تحديث #$_versionCode)\n'
        'يفتح جميع الراوترات القديمة والحديثة مباشرة ويفحص الأجهزة ويحدد السرعة!\n\n'
        '🌐 رابط التحميل من المتصفح:\n${AppVersionUrls.browserDownloadPageUrl}\n\n'
        '🐙 رابط GitHub:\n${AppVersionUrls.releasesUrl}';

    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('رابط التحديث وباركود المشاركة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'الإصدار الحالي: v$_versionName • تحديث #$_versionCode',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1565C0)),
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
            TextButton(
              onPressed: () => NativeBridge.shareText(msg),
              child: const Text('إرسال في رسالة'),
            ),
            TextButton(
              onPressed: () {
                NativeBridge.openUrl(AppVersionUrls.browserDownloadPageUrl);
              },
              child: const Text('فتح المتصفح'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('إغلاق'),
            ),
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
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                Text(url, style: const TextStyle(fontSize: 11, color: Colors.blue), maxLines: 2, overflow: TextOverflow.ellipsis),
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
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final headerColor = _tradersModeEnabled ? const Color(0xFF4A148C) : const Color(0xFF1565C0);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: headerColor,
        foregroundColor: Colors.white,
        titleSpacing: 10,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _tradersModeEnabled ? 'مدير الراوتر • نسخة التجار' : 'مدير الراوتر الذكي',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              'v$_versionName  •  تحديث #$_versionCode',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          // Red circle badge + "حدّث" button
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: InkWell(
              onTap: _handleUpdateAction,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _readyApkPath.isNotEmpty
                      ? Colors.green.shade600
                      : _updateAvailable
                          ? Colors.red.shade700
                          : Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_updateAvailable) ...[
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF1744),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      _readyApkPath.isNotEmpty
                          ? 'تثبيت التحديث'
                          : _downloading
                              ? 'تحديث $_downloadPct%'
                              : _updateAvailable
                                  ? 'حدّث الآن'
                                  : _checkingUpdate
                                      ? 'فحص...'
                                      : 'محدّث ✓',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_2),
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
              backgroundColor: Colors.orange.shade100,
              color: Colors.red,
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
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.router), label: 'الراوتر'),
          NavigationDestination(icon: Icon(Icons.devices), label: 'المتصلين'),
          NavigationDestination(icon: Icon(Icons.speed), label: 'السرعة'),
          NavigationDestination(icon: Icon(Icons.qr_code_scanner), label: 'الخزنة وQR'),
          NavigationDestination(icon: Icon(Icons.storefront), label: 'التجار و50'),
        ],
      ),
    );
  }
}
