import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/router_models.dart';
import 'services/native_bridge.dart';
import 'services/storage_service.dart';
import 'tabs/mikrotik_tab.dart';
import 'tabs/network_devices_tab.dart';
import 'tabs/otg_saudi_tab.dart';
import 'tabs/router_browser_tab.dart';
import 'tabs/router_dashboard_tab.dart';
import 'tabs/speed_qos_tab.dart';
import 'tabs/traders_upgrades_tab.dart';
import 'tabs/vault_qr_tab.dart';
import 'tabs/wifi_control_tab.dart';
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
  RouterLiveSnapshot? _liveSnapshot;
  Set<String> _knownMacs = {};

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
    final lastSnap = await StorageService.loadLastSnapshot();
    final knownMacs = await StorageService.loadKnownMacs();
    final wifi = await NativeBridge.getWifiInfo();

    if (mounted) {
      setState(() {
        _versionName = pkg['versionName']?.toString() ?? '3.0.0';
        _versionCode = (pkg['versionCode'] as num?)?.toInt() ?? 3;
        _isTradersEdition = isTraders;
        _tradersModeEnabled = isTraders || tradersMode;
        _savedRouters = routers;
        _liveSnapshot = lastSnap;
        _knownMacs = knownMacs;
        _initialIp = wifi.gateway;
        _bootstrapped = true;
      });
    }

    _checkUpdates(autoDownload: true);
  }

  String _formatNow() {
    final now = DateTime.now();
    final h = now.hour.toString().padLeft(2, '0');
    final m = now.minute.toString().padLeft(2, '0');
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} $h:$m';
  }

  Future<void> _mergeMonitorData(Map<String, dynamic> p, String routerIp) async {
    if (p['hasLoginForm'] == true && p['linkStatus'] == null && p['clients'] == null) {
      return;
    }
    final cur = _liveSnapshot ?? RouterLiveSnapshot(routerIp: routerIp);
    final rawClients = p['clients'];
    List<RouterClientInfo> clients = cur.clients;
    if (rawClients is List && rawClients.isNotEmpty) {
      clients = rawClients
          .map((e) => RouterClientInfo.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (_knownMacs.isEmpty) {
        _knownMacs = clients.map((c) => c.mac.toUpperCase()).where((m) => m.isNotEmpty).toSet();
        await StorageService.saveKnownMacs(_knownMacs);
      }
    }

    final updated = RouterLiveSnapshot(
      routerIp: routerIp,
      model: (p['model']?.toString().isNotEmpty ?? false) ? p['model'].toString() : cur.model,
      softwareVersion: (p['softwareVersion']?.toString().isNotEmpty ?? false)
          ? p['softwareVersion'].toString()
          : cur.softwareVersion,
      linkStatus: (p['linkStatus']?.toString().isNotEmpty ?? false) ? p['linkStatus'].toString() : cur.linkStatus,
      modulation: (p['modulation']?.toString().isNotEmpty ?? false) ? p['modulation'].toString() : cur.modulation,
      actualDownKbps: (p['actualDownKbps'] as num?)?.toInt() ?? cur.actualDownKbps,
      actualUpKbps: (p['actualUpKbps'] as num?)?.toInt() ?? cur.actualUpKbps,
      attainableDownKbps: (p['attainableDownKbps'] as num?)?.toInt() ?? cur.attainableDownKbps,
      attainableUpKbps: (p['attainableUpKbps'] as num?)?.toInt() ?? cur.attainableUpKbps,
      snrDownDb: (p['snrDownDb'] as num?)?.toDouble() ?? cur.snrDownDb,
      snrUpDb: (p['snrUpDb'] as num?)?.toDouble() ?? cur.snrUpDb,
      attenuationDownDb: (p['attenuationDownDb'] as num?)?.toDouble() ?? cur.attenuationDownDb,
      attenuationUpDb: (p['attenuationUpDb'] as num?)?.toDouble() ?? cur.attenuationUpDb,
      crcDown: (p['crcDown'] as num?)?.toInt() ?? cur.crcDown,
      crcUp: (p['crcUp'] as num?)?.toInt() ?? cur.crcUp,
      fecDown: (p['fecDown'] as num?)?.toInt() ?? cur.fecDown,
      fecUp: (p['fecUp'] as num?)?.toInt() ?? cur.fecUp,
      uptime: (p['uptime']?.toString().isNotEmpty ?? false) ? p['uptime'].toString() : cur.uptime,
      wifi24On: p.containsKey('wifi24On') ? p['wifi24On'] == true : cur.wifi24On,
      wifi24Channel: (p['wifi24Channel']?.toString().isNotEmpty ?? false)
          ? p['wifi24Channel'].toString()
          : cur.wifi24Channel,
      wifi24Ssid: (p['wifi24Ssid']?.toString().isNotEmpty ?? false) ? p['wifi24Ssid'].toString() : cur.wifi24Ssid,
      wifi24Enc: (p['wifi24Enc']?.toString().isNotEmpty ?? false) ? p['wifi24Enc'].toString() : cur.wifi24Enc,
      wifi5On: p.containsKey('wifi5On') ? p['wifi5On'] == true : cur.wifi5On,
      wifi5Channel: (p['wifi5Channel']?.toString().isNotEmpty ?? false)
          ? p['wifi5Channel'].toString()
          : cur.wifi5Channel,
      wifi5Ssid: (p['wifi5Ssid']?.toString().isNotEmpty ?? false) ? p['wifi5Ssid'].toString() : cur.wifi5Ssid,
      wifi5Enc: (p['wifi5Enc']?.toString().isNotEmpty ?? false) ? p['wifi5Enc'].toString() : cur.wifi5Enc,
      firewallOn: p.containsKey('firewallOn') ? p['firewallOn'] == true : cur.firewallOn,
      firewallLevel: (p['firewallLevel']?.toString().isNotEmpty ?? false)
          ? p['firewallLevel'].toString()
          : cur.firewallLevel,
      antiHackingOn: p.containsKey('antiHackingOn') ? p['antiHackingOn'] == true : cur.antiHackingOn,
      wpsEnabled: p.containsKey('wpsEnabled') ? p['wpsEnabled'] == true : cur.wpsEnabled,
      clients: clients,
      capturedAt: _formatNow(),
    );

    if (mounted) {
      setState(() => _liveSnapshot = updated);
    }
    await StorageService.saveLastSnapshot(updated);
  }

  Future<void> _upsertRouter(SavedRouter r) async {
    final list = List<SavedRouter>.from(_savedRouters);
    final idx = list.indexWhere((x) => x.id == r.id || x.ip == r.ip);
    if (idx >= 0) {
      list[idx] = r;
    } else {
      list.insert(0, r);
    }
    await StorageService.saveRouters(list);
    if (mounted) setState(() => _savedRouters = list);
  }

  Future<void> _markMacKnown(String mac) async {
    final updated = Set<String>.from(_knownMacs)..add(mac.toUpperCase());
    await StorageService.saveKnownMacs(updated);
    if (mounted) setState(() => _knownMacs = updated);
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
          PopupMenuButton<int>(
            icon: const Icon(Icons.menu, color: Color(0xFF0F172A)),
            tooltip: 'القائمة والأدوات',
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (i) => setState(() => _tabIndex = i),
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 3,
                child: Row(
                  children: [
                    Icon(Icons.confirmation_number, color: Color(0xFF10B981)),
                    SizedBox(width: 10),
                    Text('المايكروتيك وكروت النت', style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 9,
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline, color: Color(0xFFEF4444)),
                    SizedBox(width: 10),
                    Text('50 فكرة للمايكروتيك'),
                  ],
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 5,
                child: Row(
                  children: [
                    Icon(Icons.devices, color: Color(0xFF0284C7)),
                    SizedBox(width: 10),
                    Text('فحص المتصلين والحظر'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 6,
                child: Row(
                  children: [
                    Icon(Icons.qr_code_scanner, color: Color(0xFF10B981)),
                    SizedBox(width: 10),
                    Text('الخزنة وباركود الواي فاي'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 7,
                child: Row(
                  children: [
                    Icon(Icons.usb, color: Color(0xFF6366F1)),
                    SizedBox(width: 10),
                    Text('كابل OTG ورواتر السعودية'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 8,
                child: Row(
                  children: [
                    Icon(Icons.storefront, color: Color(0xFFD97706)),
                    SizedBox(width: 10),
                    Text('وضع التجار و100 فكرة'),
                  ],
                ),
              ),
            ],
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
                RouterDashboardTab(
                  snapshot: _liveSnapshot,
                  savedRouters: _savedRouters,
                  knownMacs: _knownMacs,
                  onUpsertRouter: _upsertRouter,
                  onMarkKnown: _markMacKnown,
                  onOpenBrowser: (ip, {String? autoUser, String? autoPass, bool autoSubmit = false}) {
                    setState(() => _tabIndex = 3);
                    _browserCtrl.openIpCallback?.call(
                      ip,
                      autoUser: autoUser,
                      autoPass: autoPass,
                      autoSubmit: autoSubmit,
                    );
                  },
                  onSyncFromRouter: () async {
                    if (_browserCtrl.syncAllCallback != null) {
                      await _browserCtrl.syncAllCallback!.call();
                    }
                  },
                  onJumpToDevicesTab: () => setState(() => _tabIndex = 5),
                  onJumpToControlTab: () => setState(() => _tabIndex = 2),
                  onJumpToMikrotikTab: () => setState(() => _tabIndex = 3),
                  updateAvailable: _updateAvailable,
                  downloadingUpdate: _downloading,
                  downloadPct: _downloadPct,
                  updateReadyToInstall: _readyApkPath.isNotEmpty,
                  onUpdateTap: _handleUpdateAction,
                ),
                SpeedQosTab(
                  onOpenRouterForQos: () => setState(() => _tabIndex = 4),
                ),
                WifiControlTab(
                  snapshot: _liveSnapshot,
                  onRunRouterAction: (action, payload) {
                    setState(() => _tabIndex = 4);
                    Future<void>.delayed(const Duration(milliseconds: 350), () {
                      _browserCtrl.runActionCallback?.call(action, payload);
                    });
                  },
                ),
                MikrotikTab(
                  initialSection: 0,
                  onOpenWebFig: (ip) {
                    setState(() => _tabIndex = 4);
                    _browserCtrl.openIpCallback?.call(ip);
                  },
                ),
                RouterBrowserTab(
                  controller: _browserCtrl,
                  savedRouters: _savedRouters,
                  initialIp: _initialIp,
                  onMonitorData: _mergeMonitorData,
                  onJumpToDashboard: () => setState(() => _tabIndex = 0),
                ),
                NetworkDevicesTab(
                  onJumpToRouter: () => setState(() => _tabIndex = 4),
                  snapshot: _liveSnapshot,
                ),
                VaultQrTab(
                  routers: _savedRouters,
                  onSaveRouters: (updated) async {
                    await StorageService.saveRouters(updated);
                    setState(() => _savedRouters = updated);
                  },
                  onOpenRouter: (r) {
                    setState(() => _tabIndex = 4);
                    _browserCtrl.openIpCallback?.call(
                      r.ip,
                      autoUser: r.adminUser,
                      autoPass: r.adminPass,
                      autoSubmit: r.adminPass.isNotEmpty,
                    );
                  },
                ),
                OtgSaudiTab(
                  onOpenIpInBrowser: (ip) {
                    setState(() => _tabIndex = 4);
                    _browserCtrl.openIpCallback?.call(ip);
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
                MikrotikTab(
                  initialSection: 4,
                  onOpenWebFig: (ip) {
                    setState(() => _tabIndex = 4);
                    _browserCtrl.openIpCallback?.call(ip);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE0F2FE),
        selectedIndex: _tabIndex < 5 ? _tabIndex : 0,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: Color(0xFF0284C7)),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.speed_outlined),
            selectedIcon: Icon(Icons.speed, color: Color(0xFF0284C7)),
            label: 'السرعة',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune, color: Color(0xFF10B981)),
            label: 'التحكم',
          ),
          NavigationDestination(
            icon: Icon(Icons.confirmation_number_outlined),
            selectedIcon: Icon(Icons.confirmation_number, color: Color(0xFF10B981)),
            label: 'مايكروتيك',
          ),
          NavigationDestination(
            icon: Icon(Icons.router_outlined),
            selectedIcon: Icon(Icons.router, color: Color(0xFF0284C7)),
            label: 'الراوتر',
          ),
        ],
      ),
    );
  }
}
