import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

import '../core/constants.dart';
import '../core/countries.dart';
import '../core/formatters.dart';
import '../core/usage.dart';
import '../data/app_storage.dart';
import '../models/server_item.dart';
import '../models/subscription_item.dart';
import '../parsing/import_engine.dart';
import '../parsing/link_parser.dart';
import '../parsing/routing_rules.dart';
import '../services/app_update_service.dart';
import '../services/config_builder.dart';
import '../services/ping_engine.dart';
import '../services/vpn_engine.dart';

part 'ops_subscriptions.dart';
part 'ops_ping.dart';
part 'ops_updates.dart';
part 'ops_backup.dart';
part 'ops_apps.dart';
part 'ops_features.dart';

/// مرکز state و منطق برنامه؛ UI فقط این را گوش می‌دهد (ChangeNotifier).
///
/// رفتار گروه‌بندی‌شده در پارت‌های هم‌پوشانه قرار دارد:
/// * [ops_subscriptions.dart] — آپدیت اشتراک‌ها و هشدار ترافیک
/// * [ops_ping.dart] — تست پینگ تک/گروهی/همه
/// * [ops_updates.dart] — بروزرسانی برنامه و هستهٔ Xray و پس‌زمینه
/// * [ops_backup.dart] — پشتیبان‌گیری/بازیابی
/// * [ops_apps.dart] — Split Tunneling و فهرست برنامه‌ها
class AppController extends ChangeNotifier {
  AppController() {
    engine = VpnEngine();
    ping = PingEngine(engine);
  }

  late final VpnEngine engine;
  late final PingEngine ping;

  final AppStorage storage = AppStorage.instance;

  // ---- داده‌ها -------------------------------------------------------------
  final List<ServerItem> servers = [];
  final List<SubscriptionItem> subscriptions = [];
  String selectedServerId = '';

  // ---- فیلترها و گروه‌ها ----------------------------------------------------
  String searchQuery = '';
  String countryFilter = 'ALL';
  final Set<String> bypassApps = <String>{};
  List<String> customDirectIps = <String>[];
  List<String> customDirectDomains = <String>[];
  String customRoutingName = '';
  final Set<String> collapsedGroups = <String>{};
  final Set<String> sortedGroups = <String>{};
  final Set<String> countryGroups = <String>{};
  final Set<String> favorites = <String>{};
  bool hideServerList = false;
  bool hideDeadServers = false;
  int serverSortMode = 0; // 0 پیش‌فرض، 1 نام، 2 پینگ

  // ---- تنظیمات -------------------------------------------------------------
  bool isProxyOnly = false;
  bool bypassLan = true;
  bool bypassIran = true;
  bool enableMux = false;
  bool allowInsecure = false;
  bool autoUpdateSubs = true;
  bool enableTlsFragment = false;
  String fragmentPackets = 'tlshello';
  String fragmentLength = '10-20';
  String fragmentInterval = '10-20';
  bool enableAdBlock = false;
  bool healthMonitor = false;
  bool autoConnectOnBoot = false;
  bool enableIPv6 = false;
  String selectedDns = '1.1.1.1';
  int pingTimeoutSec = 7;
  bool pingHeadMode = false;
  bool pingBestOfTwo = false;
  bool pingBypassRouting = false;
  String pingTestUrl = kDefaultPingUrl;
  String routingPreset = 'none';
  List<dynamic> presetRules = <dynamic>[];
  String settingsPin = '';
  bool settingsUnlocked = false;
  int uiSizeLevel = 1;
  AppThemeModeSetting themeMode = AppThemeModeSetting.system;

  // ---- وضعیت اتصال ----------------------------------------------------------
  bool vpnBusy = false;
  bool? pendingTarget; // true=اتصال در جریان، false=قطع در جریان
  int _pendingToken = 0;

  // ---- وضعیت‌های لحظه‌ای UI ---------------------------------------------------
  bool isTestingAll = false;
  int pingTestsCompleted = 0;
  int pingTestsTotal = 0;
  bool isFindingFastest = false;
  bool isCheckingUpdate = false;

  // ---- تایمرها ---------------------------------------------------------------
  Timer? _failoverTimer;
  int _failoverStrikes = 0;
  bool _failoverSwitching = false;
  Timer? _sleepTimer;
  Duration sleepRemaining = Duration.zero;

  // ---- امکانات جانبی ----------------------------------------------------------
  String currentIp = '';
  String currentIpCountry = '';
  bool isCheckingIp = false;
  final List<double> dlHistory = List<double>.filled(24, 0, growable: true);
  final List<double> ulHistory = List<double>.filled(24, 0, growable: true);
  final List<JsonMap> inbox = <JsonMap>[];
  bool hasUnreadMessages = false;
  String hwid = '';
  String availableVersion = '';
  String availableApkUrl = '';
  String availableChangelog = '';
  double? downloadProgress;
  String downloadStatus = '';
  String xrayLatestTag = '';
  String xrayLatestDate = '';
  String coreVersion = '...';

  // ---- قابلیت‌های ۱٫۳: هوش اتصال، تست سرعت، مصرف، امنیت --------------------
  final DailyUsageStore usage = DailyUsageStore(<String, int>{}, -1);
  bool _usageDirty = false;
  int? livePingMs; // null=غیرفعال، -1=قطع، >0=میلی‌ثانیه
  bool _livePingRunning = false;
  bool _speedTesting = false;
  int _speedChunks = 0;
  double? speedTestMbps;
  double? speedTestProgress;
  bool lockWithBiometric = false;
  int accentIndex = 0;
  bool useMaterialYou = false;
  bool autoConnectUnsafe = false;
  bool _networkWatchStarted = false;
  final Map<String, String> _countryByIp = {};
  final Set<String> _alertedSubs = <String>{};
  bool _settingsLoaded = false;

  // ---- Split Tunneling / برنامه‌ها -------------------------------------------
  List<StringMap> installedApps = <StringMap>[];
  bool appsLoading = false;
  bool iranianAutoDone = false;
  String appsQuery = '';

  bool get isConnected => engine.isConnected;
  bool get isConnecting => engine.isConnecting;
  bool get hasSleepTimer => _sleepTimer != null && sleepRemaining.inSeconds > 0;
  bool get speedTesting => _speedTesting;

  ServerItem? _selectedCache;
  ServerItem? get selectedServer {
    if (servers.isEmpty) return null;
    final cached = _selectedCache;
    if (cached != null && cached.id == selectedServerId) return cached;
    for (final s in servers) {
      if (s.id == selectedServerId) {
        _selectedCache = s;
        return s;
      }
    }
    _selectedCache = servers.first;
    return _selectedCache;
  }

  // ---- پیام‌های لحظه‌ای (Toast) -------------------------------------------------
  final ValueNotifier<String?> toast = ValueNotifier<String?>(null);

  void showSnack(String msg) => toast.value = msg;

  void addInboxMessage(String title, String body) {
    inbox.insert(0, {
      'title': title,
      'body': body,
      'time':
          '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}',
    });
    hasUnreadMessages = true;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // راه‌اندازی و ذخیره‌سازی
  // ---------------------------------------------------------------------------

  Future<void> init() async {
    await storage.init();
    try {
      await engine.initialize();
    } catch (e) {
      showSnack('راه‌اندازی هسته Xray ناموفق بود: $e');
    }
    await _loadAll();
    unawaited(_loadCoreVersion());
    await _syncNativeConnectionState(isConnected, engine.state.value);
    await _consumePendingQuickAction();

    Future.delayed(const Duration(milliseconds: 1500), () async {
      if (_settingsLoaded) {
        await autoUpdateOldSubscriptions();
        checkTrafficAlerts();
        await checkForAppUpdate(silent: true);
        await _setupBackgroundUpdates();
      }
    });
  }

  Future<void> _loadCoreVersion() async {
    try {
      final v = await engine.coreVersion();
      if (v.isNotEmpty) {
        coreVersion = 'Xray $v';
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _loadAll() async {
    final prefs = storage.prefsSync;

    // --- داده‌ها (سرورها/اشتراک‌ها) ---
    final (loadedServers, loadedSubs, _) = await storage.loadData();
    servers
      ..clear()
      ..addAll(loadedServers);
    subscriptions
      ..clear()
      ..addAll(loadedSubs);

    // --- hwid ---
    var savedHwid = prefs.getString('hwid') ?? '';
    if (savedHwid.isEmpty) {
      final rnd = Random.secure();
      savedHwid = List.generate(
        16,
        (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
    }
    hwid = savedHwid;

    // --- تنظیمات ---
    selectedServerId = prefs.getString('selectedServerId') ?? '';
    isProxyOnly = false;
    bypassLan = prefs.getBool('bypassLan') ?? true;
    bypassIran = prefs.getBool('bypassIran') ?? true;
    enableMux = prefs.getBool('enableMux') ?? false;
    allowInsecure = prefs.getBool('allowInsecureDefault') ?? false;
    autoUpdateSubs = prefs.getBool('autoUpdateSubs') ?? true;
    enableTlsFragment = prefs.getBool('enableTlsFragment') ?? false;
    fragmentPackets = prefs.getString('fragmentPackets') ?? 'tlshello';
    fragmentLength = prefs.getString('fragmentLength') ?? '10-20';
    fragmentInterval = prefs.getString('fragmentInterval') ?? '10-20';
    enableAdBlock = prefs.getBool('enableAdBlock') ?? false;
    healthMonitor = prefs.getBool('connectionHealthMonitor') ??
        prefs.getBool('autoFailover') ??
        false;
    autoConnectOnBoot = prefs.getBool('auto_connect_on_boot') ?? false;
    selectedDns = prefs.getString('selectedDns') ?? '1.1.1.1';
    pingTimeoutSec = const [5, 7, 10, 15].contains(prefs.getInt('pingProxyTimeoutSec'))
        ? prefs.getInt('pingProxyTimeoutSec')!
        : 7;
    pingHeadMode = prefs.getBool('x_pingHead') ?? false;
    pingBestOfTwo = prefs.getBool('pingBestOfTwo') ?? false;
    pingBypassRouting = prefs.getBool('pingBypassRouting') ?? false;
    pingTestUrl = prefs.getString('pingTestUrl') ?? kDefaultPingUrl;
    enableIPv6 = prefs.getBool('enableIPv6') ?? false;
    bypassApps
      ..clear()
      ..addAll(prefs.getStringList('bypassApps') ?? const <String>[]);
    customDirectIps
      ..clear()
      ..addAll(prefs.getStringList('customDirectIps') ?? const <String>[]);
    customDirectDomains
      ..clear()
      ..addAll(prefs.getStringList('customDirectDomains') ?? const <String>[]);
    customRoutingName = prefs.getString('customRoutingName') ?? '';
    iranianAutoDone = prefs.getBool('iranianAutoDone') ?? false;
    countryGroups
      ..clear()
      ..addAll(prefs.getStringList('countryGroups') ?? const <String>[]);
    favorites
      ..clear()
      ..addAll(prefs.getStringList('favoriteServerIds') ?? const <String>[]);
    hideDeadServers = prefs.getBool('x_hideDead') ?? false;
    serverSortMode = prefs.getInt('x_sortMode') ?? 0;
    settingsPin = prefs.getString('x_pin') ?? '';
    routingPreset = prefs.getString('x_routingPreset') ?? 'none';
    themeMode = AppThemeModeSetting
        .values[(prefs.getInt('saved_theme_mode_v2') ?? 0)
            .clamp(0, AppThemeModeSetting.values.length - 1)];
    uiSizeLevel =
        (prefs.getInt('ui_size_level') ?? 1).clamp(0, kUiScaleFactors.length - 1);

    // مهاجرت یک‌بارهٔ قوانین روتینگ پیش‌فرض ایران
    if (prefs.getBool('routing_parser_v2_migrated') != true) {
      final parsed = parseRoutingInput(kBuiltinIranRoutingLink);
      if (parsed != null) {
        customDirectIps = {...customDirectIps, ...parsed.directIps}.toList();
        customDirectDomains = {
          ...customDirectDomains,
          ...parsed.directDomains
        }.toList();
        if (customRoutingName.isEmpty) customRoutingName = parsed.name;
      }
      await prefs.setBool('routing_parser_v2_migrated', true);
    }
    if (selectedServerId.isEmpty && servers.isNotEmpty) {
      selectedServerId = servers.first.id;
    }
    lockWithBiometric = prefs.getBool('x_biometric_lock') ?? false;
    accentIndex =
        (prefs.getInt('x_accent') ?? 0).clamp(0, kAccentChoices.length - 1);
    useMaterialYou = prefs.getBool('x_material_you') ?? false;
    autoConnectUnsafe = prefs.getBool('auto_connect_unsafe') ?? false;
    try {
      final raw = prefs.getString('daily_usage_json');
      if (raw != null) {
        final m = jsonDecode(raw);
        if (m is Map) {
          m.forEach((k, v) {
            if (v is int) usage.byDay[k.toString()] = v;
          });
        }
      }
    } catch (_) {}
    usage.trim(DateTime.now());

    await loadPresetRules();
    _settingsLoaded = true;
    notifyListeners();
  }

  /// ذخیرهٔ همهٔ تنظیمات سبک + زمان‌بندی ذخیرهٔ داده‌ها.
  Future<void> persist() async {
    final prefs = storage.prefsSync;
    await prefs.setString('selectedServerId', selectedServerId);
    await prefs.setBool('isProxyOnly', isProxyOnly);
    await prefs.setBool('bypassLan', bypassLan);
    await prefs.setBool('bypassIran', bypassIran);
    await prefs.setBool('enableMux', enableMux);
    await prefs.setBool('allowInsecureDefault', allowInsecure);
    await prefs.setBool('autoUpdateSubs', autoUpdateSubs);
    await prefs.setBool('enableTlsFragment', enableTlsFragment);
    await prefs.setString('fragmentPackets', fragmentPackets);
    await prefs.setString('fragmentLength', fragmentLength);
    await prefs.setString('fragmentInterval', fragmentInterval);
    await prefs.setBool('enableAdBlock', enableAdBlock);
    await prefs.setBool('connectionHealthMonitor', healthMonitor);
    await prefs.setBool('auto_connect_on_boot', autoConnectOnBoot);
    await prefs.setString('selectedDns', selectedDns);
    await prefs.setInt('pingProxyTimeoutSec', pingTimeoutSec);
    await prefs.setBool('pingBestOfTwo', pingBestOfTwo);
    await prefs.setBool('pingBypassRouting', pingBypassRouting);
    await prefs.setBool('enableIPv6', enableIPv6);
    await prefs.setStringList('bypassApps', bypassApps.toList());
    await prefs.setStringList('customDirectIps', customDirectIps);
    await prefs.setStringList('customDirectDomains', customDirectDomains);
    await prefs.setString('customRoutingName', customRoutingName);
    await prefs.setBool('iranianAutoDone', iranianAutoDone);
    await prefs.setString('pingTestUrl', pingTestUrl);
    await prefs.setStringList('countryGroups', countryGroups.toList());
    await prefs.setStringList('favoriteServerIds', favorites.toList());
    await prefs.setString('hwid', hwid);
    await prefs.setBool('x_biometric_lock', lockWithBiometric);
    await prefs.setInt('x_accent', accentIndex);
    await prefs.setBool('x_material_you', useMaterialYou);
    await prefs.setBool('auto_connect_unsafe', autoConnectUnsafe);
    if (_usageDirty) {
      _usageDirty = false;
      await prefs.setString('daily_usage_json', jsonEncode(usage.byDay));
    }

    final active = selectedServer;
    if (active != null) {
      await prefs.setString(
        'native_ready_config',
        buildCustomizedConfig(active.fullJsonConfig, configOptions),
      );
      await prefs.setString('native_ready_remark', active.remark);
    } else {
      await prefs.remove('native_ready_config');
      await prefs.remove('native_ready_remark');
    }
    storage.scheduleDataSave(servers, subscriptions);
  }

  /// اعمال یک تغییر تنظیم + ذخیره + (اختیاری) اتصال مجدد.
  Future<void> updateSetting(
    VoidCallback change, {
    bool reconnect = false,
  }) async {
    change();
    notifyListeners();
    await persist();
    if (reconnect) await reconnectIfNeeded();
  }

  ConfigOptions get configOptions => ConfigOptions(
        selectedDns: selectedDns,
        bypassLan: bypassLan,
        bypassIran: bypassIran,
        enableMux: enableMux,
        allowInsecure: allowInsecure,
        enableAdBlock: enableAdBlock,
        enableIPv6: enableIPv6,
        enableTlsFragment: enableTlsFragment,
        fragmentPackets: fragmentPackets,
        fragmentLength: fragmentLength,
        fragmentInterval: fragmentInterval,
        customDirectIps: customDirectIps,
        customDirectDomains: customDirectDomains,
        presetRules: presetRules,
      );

  PingSettings get pingSettings => PingSettings(
        url: pingTestUrl,
        timeoutSec: pingTimeoutSec,
        headMode: pingHeadMode,
        bestOfTwo: pingBestOfTwo,
        allowInsecure: allowInsecure,
        keepRouting: pingBypassRouting,
      );

  Future<void> loadPresetRules() async {
    if (routingPreset == 'none') {
      presetRules = <dynamic>[];
      return;
    }
    try {
      final text = await rootBundle.loadString(
          'assets/routing/custom_routing_white_$routingPreset.json');
      final decoded = jsonDecode(text);
      presetRules = decoded is List ? decoded : <dynamic>[];
    } catch (_) {
      presetRules = <dynamic>[];
    }
  }

  // ---------------------------------------------------------------------------
  // اتصال / قطع
  // ---------------------------------------------------------------------------

  Future<void> _syncNativeConnectionState(bool connected, String status) async {
    try {
      final prefs = storage.prefsSync;
      await prefs.setBool('bg_vpn_connected', connected);
      await kQuickControlsChannel.invokeMethod('setConnectionState', {
        'connected': connected,
        'status': status,
      });
    } catch (_) {}
  }

  Future<void> _consumePendingQuickAction() async {
    try {
      final action =
          await kQuickControlsChannel.invokeMethod('consumePendingAction');
      if (action == 'toggleVpn') {
        await toggleVpn();
      } else if (action == 'safeDisconnect' && (isConnected || isConnecting)) {
        await stopVpn();
      }
    } catch (_) {}
  }

  Future<void> _setupBackgroundUpdates() async {
    try {
      await UpdateNotifier.init();
      await UpdateNotifier.requestPermission();
      await Workmanager().initialize(shinUpdateDispatcher, isInDebugMode: false);
      await Workmanager().registerPeriodicTask(
        'shin-update-check',
        'shinUpdateCheck',
        frequency: const Duration(hours: 12),
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } catch (_) {}
  }

  /// نقطهٔ اتصال لیسنر وضعیت — از UI فراخوانی می‌شود.
  void attachStatusListener() {
    engine.status.addListener(_onEngineStatusChanged);
  }

  void detachStatusListener() {
    engine.status.removeListener(_onEngineStatusChanged);
  }

  void _onEngineStatusChanged() {
    final st = engine.status.value;
    dlHistory
      ..removeAt(0)
      ..add(st.downloadSpeed.toDouble());
    ulHistory
      ..removeAt(0)
      ..add(st.uploadSpeed.toDouble());

    if (st.state == 'CONNECTED' && currentIp.isEmpty && !isCheckingIp) {
      unawaited(checkRealIp());
    } else if (st.state == 'DISCONNECTED') {
      currentIp = '';
      currentIpCountry = '';
    }

    // وضعیت‌های هستهٔ موقت پینگ اصلاً به اینجا نمی‌رسند (engine منتشر نمی‌کند).
    // ثبت مصرف روزانه (delta-safe نسبت به شمارندهٔ هسته)
    _usageDirty = usage.apply(
          st.download + st.upload,
          DailyUsageStore.dayKey(DateTime.now()),
        ) ||
        _usageDirty;
    if (st.state == 'CONNECTED') {
      _startHealthWatchdog();
      _startLivePing();
    } else if (st.state == 'DISCONNECTED') {
      _stopHealthWatchdog();
      _stopLivePing();
      _cancelSleepTimer(silent: true);
      if (_usageDirty) {
        _usageDirty = false;
        unawaited(storage
            .setValue('daily_usage_json', jsonEncode(usage.byDay)));
      }
    }
    unawaited(_syncNativeConnectionState(st.state == 'CONNECTED', st.state));
    notifyListeners();
  }

  Future<void> _waitForState(String target, {int ms = 2500}) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end) && engine.rawStatus.state != target) {
      await Future.delayed(const Duration(milliseconds: 150));
    }
  }

  Future<void> stopVpn() async {
    engine.overrideState('DISCONNECTING');
    notifyListeners();
    unawaited(_syncNativeConnectionState(false, 'DISCONNECTING'));
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        await engine.stop();
      } catch (_) {}
      await _waitForState('DISCONNECTED');
      if (engine.rawStatus.state == 'DISCONNECTED') break;
    }
    engine.overrideState('DISCONNECTED');
    notifyListeners();
    await _syncNativeConnectionState(false, 'DISCONNECTED');
    pendingTarget = null;
    notifyListeners();
  }

  Future<void> toggleVpn() async {
    if (vpnBusy || pendingTarget != null) return;
    vpnBusy = true;
    HapticFeedback.mediumImpact();
    final wantConnect = !(isConnected || isConnecting);
    var started = false;
    try {
      if (!wantConnect) {
        pendingTarget = false;
        notifyListeners();
        await stopVpn();
        return;
      }

      final target = selectedServer;
      if (target == null) {
        showSnack('لطفاً ابتدا یک سرور اضافه کنید');
        return;
      }

      if (!isProxyOnly && !await engine.requestPermission()) {
        showSnack('مجوز ساخت تونل VPN توسط سیستم صادر نشد');
        return;
      }

      pendingTarget = true;
      final token = ++_pendingToken;
      notifyListeners();
      Future.delayed(const Duration(seconds: 15), () {
        if (_pendingToken == token && pendingTarget == true) {
          pendingTarget = null;
          notifyListeners();
        }
      });

      await persist();
      final finalConfig =
          buildCustomizedConfig(target.fullJsonConfig, configOptions);
      await engine.start(
        remark: target.remark,
        config: finalConfig,
        proxyOnly: isProxyOnly,
        blockedApps: bypassApps.isEmpty ? null : bypassApps.toList(),
      );
      started = true;
    } catch (e) {
      showSnack('خطا در برقراری اتصال: $e');
    } finally {
      vpnBusy = false;
      if (wantConnect && !started && pendingTarget == true) {
        pendingTarget = null;
        notifyListeners();
      }
    }
  }

  Future<void> reconnectIfNeeded() async {
    if (!isConnected && !isConnecting) return;
    try {
      await engine.stop();
    } catch (_) {}
    for (var i = 0; i <= 24 && engine.rawStatus.state != 'DISCONNECTED'; i++) {
      await Future.delayed(const Duration(milliseconds: 120));
    }
    pendingTarget = null;
    notifyListeners();
    await toggleVpn();
  }

  Future<void> selectServer(ServerItem server) async {
    selectedServerId = server.id;
    _selectedCache = server;
    notifyListeners();
    await persist();
    await reconnectIfNeeded();
  }

  // ---------------------------------------------------------------------------
  // علاقه‌مندی‌ها (کلید پایدار: rawUrl یا subId|remark تا با آپدیت اشتراک نپرد)
  // ---------------------------------------------------------------------------

  String favKey(ServerItem s) =>
      s.rawUrl.isNotEmpty ? s.rawUrl : '${s.subId}|${s.remark}';

  bool isFav(ServerItem s) =>
      favorites.contains(favKey(s)) || favorites.contains(s.id);

  void toggleFavorite(ServerItem server) {
    final key = favKey(server);
    final wasFav = isFav(server);
    favorites.remove(server.id);
    if (wasFav) {
      favorites.remove(key);
    } else {
      favorites.add(key);
    }
    notifyListeners();
    persist();
  }

  // ---------------------------------------------------------------------------
  // تست IP واقعی
  // ---------------------------------------------------------------------------

  Future<JsonMap?> _fetchJson(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final data = jsonDecode(body);
      return data is Map<String, dynamic> ? data : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> checkRealIp() async {
    if (isCheckingIp) return;
    isCheckingIp = true;
    notifyListeners();
    try {
      final info = await _fetchJson('https://api.country.is/');
      if (info != null) {
        currentIp = (info['ip'] ?? '').toString();
        currentIpCountry = (info['country'] ?? '').toString();
      }
    } catch (_) {
    } finally {
      isCheckingIp = false;
      notifyListeners();
    }
  }

  Future<JsonMap?> fetchJsonPublic(String url) => _fetchJson(url);

  // ---------------------------------------------------------------------------
  // تشخیص کشور سرورها (پس از تست پینگ)
  // ---------------------------------------------------------------------------

  Future<void> _resolveServerCountry(ServerItem server) async {
    if (server.countryCode.isNotEmpty) return;
    final ep = extractServerEndpoint(server.fullJsonConfig);
    if (ep == null) return;
    try {
      final addr =
          await InternetAddress.lookup(ep.host).timeout(const Duration(seconds: 4));
      if (addr.isEmpty) return;
      final ip = addr.first.address;
      var code = _countryByIp[ip] ?? '';
      if (code.isEmpty) {
        final info = await _fetchJson('https://api.country.is/$ip');
        code = (info?['country'] ?? '').toString();
        if (code.isNotEmpty) _countryByIp[ip] = code;
      }
      if (code.isNotEmpty) server.countryCode = code;
    } catch (_) {}
  }

  Future<void> ensureCountries(List<ServerItem> list) async {
    final missing = list.where((x) => x.countryCode.isEmpty).toList();
    if (missing.isEmpty) return;
    var next = 0;
    Future<void> worker() async {
      while (next < missing.length) {
        final server = missing[next++];
        await _resolveServerCountry(server);
        if (server.countryCode.isEmpty) {
          server.countryCode = detectCountryFromText(server.remark);
        }
      }
    }

    await Future.wait([
      for (var i = 0; i < 8 && i < missing.length; i++) worker(),
    ]);
    storage.scheduleDataSave(servers, subscriptions);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // مرتب‌سازی سرورها
  // ---------------------------------------------------------------------------

  int _pingRank(ServerItem s) {
    final p = s.pingFor(PingMode.real);
    if (p == null) return 2;
    if (p <= 0) return 3;
    return 1;
  }

  /// مرتب‌سازی پایدار: متصل → علاقه‌مندی → حالت مرتب‌سازی → رتبهٔ پینگ.
  List<ServerItem> orderServers(List<ServerItem> list, {bool sorted = false}) {
    final entries = List<(int, ServerItem)>.generate(
      list.length,
      (i) => (i, list[i]),
    );
    final bool wantPingSort = sorted || serverSortMode == 2;
    final bool wantNameSort = serverSortMode == 1;
    entries.sort((a, b) {
      final (ia, sa) = a;
      final (ib, sb) = b;
      final ca = (isConnected && sa.id == selectedServerId) ? 0 : 1;
      final cb = (isConnected && sb.id == selectedServerId) ? 0 : 1;
      if (ca != cb) return ca.compareTo(cb);
      final fa = isFav(sa) ? 0 : 1;
      final fb = isFav(sb) ? 0 : 1;
      if (fa != fb) return fa.compareTo(fb);
      int r;
      if (wantNameSort) {
        r = sa.remark.toLowerCase().compareTo(sb.remark.toLowerCase());
        if (r != 0) return r;
      } else if (wantPingSort) {
        r = _pingRank(sa).compareTo(_pingRank(sb));
        if (r != 0) return r;
        r = (sa.pingFor(PingMode.real) ?? 0)
            .compareTo(sb.pingFor(PingMode.real) ?? 0);
        if (r != 0) return r;
      }
      return ia.compareTo(ib); // tie-break پایدار: حفظ ترتیب اصلی
    });
    return [for (final (_, s) in entries) s];
  }

  // ---------------------------------------------------------------------------
  // تایمر قطع خودکار (Sleep Timer)
  // ---------------------------------------------------------------------------

  void startSleepTimer(Duration duration) {
    _sleepTimer?.cancel();
    sleepRemaining = duration;
    notifyListeners();
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (t) async {
      sleepRemaining -= const Duration(seconds: 1);
      if (sleepRemaining.inSeconds <= 0) {
        t.cancel();
        _sleepTimer = null;
        sleepRemaining = Duration.zero;
        notifyListeners();
        if (isConnected || isConnecting) await stopVpn();
        addInboxMessage('تایمر خواب', 'اتصال به‌صورت خودکار قطع شد.');
      } else {
        notifyListeners();
      }
    });
  }

  void _cancelSleepTimer({bool silent = false}) {
    final had = _sleepTimer != null;
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepRemaining = Duration.zero;
    if (had && !silent) showSnack('تایمر قطع خودکار لغو شد');
    notifyListeners();
  }

  void cancelSleepTimer() => _cancelSleepTimer();

  // ---------------------------------------------------------------------------
  // پایش سلامت اتصال — فقط پیشنهاد می‌دهد؛ تعویض با تأیید کاربر
  // ---------------------------------------------------------------------------

  void _startHealthWatchdog() {
    _failoverTimer?.cancel();
    _failoverStrikes = 0;
    if (!healthMonitor) return;
    _failoverTimer = Timer.periodic(const Duration(seconds: 120), (_) async {
      if (!isConnected || _failoverSwitching) return;
      if (selectedServer == null) return;
      final ms = await ping.measureThroughTunnel(pingSettings);
      if (ms > 0) {
        _failoverStrikes = 0;
        return;
      }
      _failoverStrikes++;
      if (_failoverStrikes < 3) return;
      _failoverStrikes = 0;
      if (!healthMonitor) return;
      _failoverSwitching = true;
      try {
        final best = bestRankedServer();
        final current = selectedServer;
        if (best != null &&
            current != null &&
            best.id != current.id &&
            (best.pingFor(PingMode.real) ?? 0) > 0) {
          addInboxMessage(
            'اتصال ناپایدار',
            'پیشنهاد: به سرور «${best.remark}» با پینگ '
                '${best.pingFor(PingMode.real)}ms سوئیچ کنید.',
          );
          showSnack(
              'اتصال ناپایدار است — پیشنهاد تعویض به: ${best.remark}');
        }
      } finally {
        _failoverSwitching = false;
      }
    });
  }

  void _stopHealthWatchdog() {
    _failoverTimer?.cancel();
    _failoverTimer = null;
    _failoverStrikes = 0;
    _failoverSwitching = false;
  }

  /// سریع‌ترین سرور بر اساس آخرین پینگ‌ها (بدون تغییر state).
  ServerItem? bestRankedServer() {
    final ranked = servers
        .where((s) => (s.pingFor(PingMode.real) ?? -1) > 0)
        .toList()
      ..sort((a, b) => (a.pingFor(PingMode.real)!)
          .compareTo(b.pingFor(PingMode.real)!));
    return ranked.isEmpty ? null : ranked.first;
  }

  // ---------------------------------------------------------------------------
  // حذف سرورهای خراب
  // ---------------------------------------------------------------------------

  int removeFailedServers() {
    final before = servers.length;
    servers.removeWhere((s) {
      final p = s.pingFor(PingMode.real);
      return p != null && p <= 0 && s.id != selectedServerId;
    });
    final removed = before - servers.length;
    if (removed > 0) {
      notifyListeners();
      persist();
    }
    return removed;
  }

  // ---------------------------------------------------------------------------
  // قوانین روتینگ سفارشی
  // ---------------------------------------------------------------------------

  Future<bool> applyRoutingText(String rawText) async {
    final parsed = parseRoutingInput(rawText);
    if (parsed == null) return false;
    customDirectIps = parsed.directIps;
    customDirectDomains = parsed.directDomains;
    customRoutingName = parsed.name;
    bypassIran = true;
    notifyListeners();
    await persist();
    await reconnectIfNeeded();
    showSnack(
      'قوانین روتینگ ذخیره شد (${parsed.directIps.length} رنج IP و ${parsed.directDomains.length} دامنه) ✅',
    );
    return true;
  }

  Future<void> clearRoutingRules() async {
    customDirectIps.clear();
    customDirectDomains.clear();
    customRoutingName = '';
    notifyListeners();
    await persist();
    await reconnectIfNeeded();
    showSnack('قوانین روتینگ سفارشی پاک شدند');
  }

  // ---------------------------------------------------------------------------
  // وارد کردن ورودی کاربر (لینک/اشتراک/روتینگ/JSON)
  // ---------------------------------------------------------------------------

  Future<void> importFromClipboard() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      showSnack('کلیپ‌بورد خالی است! 📋');
      return;
    }
    await processInput(text);
  }

  Future<void> processInput(
    String input, {
    String? name,
    String? fallbackUrl,
  }) async {
    final text = input.trim();
    if (text.isEmpty) return;

    if (text.toLowerCase().startsWith('happ://routing/')) {
      final ok = await applyRoutingText(text);
      if (!ok) showSnack('فرمت قوانین روتینگ معتبر نیست');
      return;
    }

    final isUrl =
        RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(text);
    if (isUrl) {
      final existing = subscriptions.where((s) => s.url == text);
      if (existing.isNotEmpty) {
        showSnack('این اشتراک قبلاً ثبت شده؛ در حال بروزرسانی...');
        await updateSubscription(existing.first);
        return;
      }

      var subName = (name ?? '').trim();
      var auto = false;
      if (subName.isEmpty) {
        final frag = Uri.tryParse(text)?.fragment ?? '';
        subName = frag.isNotEmpty
            ? LinkParser.safeDecode(frag)
            : 'اشتراک ${subscriptions.length + 1}';
        auto = frag.isEmpty;
      }

      final sub = SubscriptionItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: subName,
        url: text,
        fallbackUrl: (fallbackUrl ?? '').trim(),
        autoName: auto,
      );
      subscriptions.add(sub);
      notifyListeners();
      await persist();
      await updateSubscription(sub);
      return;
    }

    final report = buildImportPublic(text, subId: 'manual', subName: 'دستی');
    final existingUrls = servers
        .where((s) => s.subId == 'manual')
        .map((s) => s.rawUrl)
        .toSet();
    final fresh = report.servers
        .where((s) => s.rawUrl.isEmpty || !existingUrls.contains(s.rawUrl))
        .toList();

    if (fresh.isNotEmpty) {
      servers.addAll(fresh);
      if (selectedServerId.isEmpty) selectedServerId = fresh.first.id;
      notifyListeners();
      await persist();
    }

    if (report.failed > 0 ||
        report.unsupported.isNotEmpty ||
        report.added == 0) {
      lastImportReport = ('افزودن دستی', report);
      notifyListeners();
    } else if (fresh.isEmpty) {
      showSnack('این سرورها قبلاً در لیست وجود داشتند.');
    } else {
      showSnack('${fresh.length} سرور جدید اضافه شد ✅');
    }
  }

  /// آخرین گزارش import برای نمایش sheet از سمت UI.
  (String, ImportReport)? lastImportReport;

  ImportReport buildImportPublic(String body,
          {required String subId, required String subName}) =>
      buildImport(body, subId: subId, subName: subName);

  // ---------------------------------------------------------------------------
  // پروفایل اپراتورها
  // ---------------------------------------------------------------------------

  Future<void> applyCarrierPreset(String key) async {
    switch (key) {
      case 'mci':
        enableTlsFragment = true;
        fragmentPackets = 'tlshello';
        fragmentLength = '10-20';
        fragmentInterval = '10-20';
        selectedDns = '1.1.1.1';
        addInboxMessage('پروفایل اپراتور', 'تنظیمات همراه اول اعمال شد.');
        showSnack('پروفایل همراه اول اعمال شد ✅');
        break;
      case 'irancell':
        enableTlsFragment = true;
        fragmentPackets = '1-3';
        fragmentLength = '5-10';
        fragmentInterval = '5-10';
        selectedDns = '8.8.8.8';
        addInboxMessage('پروفایل اپراتور', 'تنظیمات ایرانسل اعمال شد.');
        showSnack('پروفایل ایرانسل اعمال شد ✅');
        break;
      case 'wifi':
        enableTlsFragment = false;
        selectedDns = '1.1.1.1';
        addInboxMessage('پروفایل اپراتور', 'تنظیمات وای‌فای اعمال شد.');
        showSnack('پروفایل وای‌فای اعمال شد ✅');
        break;
    }
    notifyListeners();
    await persist();
    await reconnectIfNeeded();
  }

  // ---------------------------------------------------------------------------
  // گروه‌ها
  // ---------------------------------------------------------------------------

  /// سرورهای یک گروه (برای تست پینگ گروهی و حذف).
  List<ServerItem> serversForGroup(String id) =>
      servers.where((s) => s.subId == id).toList();

  /// اطلاع‌رسانی عمومی برای UI (wrapper امن notifyListeners).
  void rebuild() => notifyListeners();

  /// حذف یک اشتراک و سرورهایش.
  Future<void> deleteSubscription(SubscriptionItem sub) async {
    servers.removeWhere((s) => s.subId == sub.id);
    subscriptions.removeWhere((s) => s.id == sub.id);
    _selectedCache = null;
    if (!servers.any((s) => s.id == selectedServerId)) {
      selectedServerId = servers.isNotEmpty ? servers.first.id : '';
    }
    notifyListeners();
    await persist();
  }

  /// حذف همهٔ سرورهای دستی.
  Future<void> deleteManualServers() async {
    servers.removeWhere((s) => s.subId == 'manual');
    if (!servers.any((s) => s.id == selectedServerId)) {
      selectedServerId = servers.isNotEmpty ? servers.first.id : '';
    }
    notifyListeners();
    await persist();
  }

  /// حذف یک سرور تکی.
  Future<void> deleteServer(ServerItem server) async {
    servers.removeWhere((x) => x.id == server.id);
    if (selectedServerId == server.id) {
      _selectedCache = null;
      selectedServerId = servers.isNotEmpty ? servers.first.id : '';
    }
    notifyListeners();
    await persist();
  }

  void toggleGroupCollapsed(String id) {
    if (collapsedGroups.contains(id)) {
      collapsedGroups.remove(id);
    } else {
      collapsedGroups.add(id);
    }
    notifyListeners();
  }

  void toggleGroupSorted(String id) {
    if (sortedGroups.contains(id)) {
      sortedGroups.remove(id);
    } else {
      sortedGroups.add(id);
    }
    notifyListeners();
  }

  Future<void> toggleGroupByCountry(String id, List<ServerItem> group) async {
    if (countryGroups.contains(id)) {
      countryGroups.remove(id);
    } else {
      countryGroups.add(id);
      unawaited(ensureCountries(group));
    }
    notifyListeners();
    await persist();
  }

  void setCountryFilter(String code) {
    countryFilter = code;
    notifyListeners();
  }

  void setSearchQuery(String q) {
    searchQuery = q;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // پاکسازی کامل
  // ---------------------------------------------------------------------------

  Future<void> resetEverything() async {
    if (isConnected || isConnecting) await stopVpn();
    servers.clear();
    subscriptions.clear();
    customDirectIps.clear();
    customDirectDomains.clear();
    customRoutingName = '';
    selectedServerId = '';
    countryFilter = 'ALL';
    favorites.clear();
    _selectedCache = null;
    notifyListeners();
    await persist();
    showSnack('تمام سرورها و داده‌ها پاکسازی شدند');
  }

  // ---------------------------------------------------------------------------
  // تم و اندازهٔ UI
  // ---------------------------------------------------------------------------

  Future<void> setTheme(AppThemeModeSetting mode) async {
    themeMode = mode;
    notifyListeners();
    await storage.setValue('saved_theme_mode_v2', mode.index);
  }

  Future<void> setUiSizeLevel(int level) async {
    uiSizeLevel = level.clamp(0, kUiScaleFactors.length - 1);
    notifyListeners();
    await storage.setValue('ui_size_level', uiSizeLevel);
  }

  // ---------------------------------------------------------------------------
  // اسکن QR
  // ---------------------------------------------------------------------------

  Future<void> scanQrFromCamera() async {
    try {
      final code =
          await kQuickControlsChannel.invokeMethod<String>('scanQrCode');
      if (code != null && code.trim().isNotEmpty) {
        await processInput(code.trim());
      }
    } on PlatformException catch (e) {
      showSnack('اسکنر QR در دسترس نیست: ${e.message ?? e.code}');
    } catch (_) {
      showSnack('اسکن QR انجام نشد');
    }
  }
}

// (کلاس کمکی باقی‌مانده از نسخهٔ اولیه حذف شد.)

