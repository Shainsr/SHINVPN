part of 'app_controller.dart';

/// قابلیت‌های نسخهٔ ۱٫۳+: اتصال هوشمند، پینگ زنده، تست سرعت،
/// watcher شبکه، ثبت مصرف، import فایل و هماهنگ‌ساز وضعیت اتصال.
extension FeatureOps on AppController {
  // ---------------------------------------------------------------------------
  // هماهنگ‌ساز وضعیت اتصال — رفع باگ «دایره وضعیت تغییر نمی‌کند».
  //
  // هر ۲ ثانیه وضعیت واقعی مستقیماً از کلاس‌های بومی پلاگین خوانده می‌شود
  // (V2rayCoreManager/AppConfigs — مستقل از EventChannel و broadcast) و با
  // وضعیت Dart مقایسه می‌شود؛ هر تفاوتی بلافاصله همگام می‌شود. نتیجه: UI
  // همیشه با سرویس واقعی همگام است، حتی وقتی EventChannel رویداد نمی‌فرستد.
  // ---------------------------------------------------------------------------

  void _startStateWatchdog() {
    _stateWatchdogTimer ??= Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(_reconcileConnectionState());
    });
  }

  Future<void> _reconcileConnectionState() async {
    if (stopInProgress) return; // در حین قطع، وضعیت را برنگردان
    final native = await engine.nativeState();
    if (native == null) return;
    final known = engine.rawStatus.state;
    if (native == known) return; // همگام

    if (native == 'CONNECTED') {
      // هسته واقعاً اجراست — وضعیت Dart همگام و نیت‌ها پاک می‌شوند
      engine.overrideState('CONNECTED');
      if (pendingTarget == true) showSnack('اتصال برقرار شد ✅');
      pendingTarget = null;
      rebuild();
    } else if (native == 'CONNECTING') {
      if (known != 'CONNECTED') {
        engine.overrideState('CONNECTING');
        rebuild();
      }
    } else if (native == 'DISCONNECTED' && known != 'DISCONNECTED') {
      engine.overrideState('DISCONNECTED');
      if (pendingTarget == true) {
        showSnack('اتصال برقرار نشد ❌');
        pendingTarget = null;
      }
      rebuild();
    }
  }

  // ---------------------------------------------------------------------------
  // اتصال هوشمند: سریع‌ترین سرور پینگ‌دار (در نبود پینگ، تست سریع ۱۲ سرور)
  // ---------------------------------------------------------------------------

  Future<void> smartConnect() async {
    if (isFindingFastest || isTestingAll || vpnBusy) return;
    if (servers.isEmpty) {
      showSnack('لطفاً ابتدا یک سرور اضافه کنید');
      return;
    }
    if (isConnected || isConnecting) {
      await findFastest();
      return;
    }
    isFindingFastest = true;
    rebuild();
    try {
      var best = bestRankedServer();
      if (best == null) {
        final sample = servers.take(12).toList();
        showSnack('تست سریع ${sample.length} سرور…');
        await ping.measureBatch(pingSettings, sample, (srv, ms) {
          srv.pings[PingMode.real.name] = ms;
        });
        rebuild();
        best = bestRankedServer();
      }
      if (best == null) {
        showSnack('هیچ سروری پاسخ نداد — اتصال برقرار نشد');
        return;
      }
      selectedServerId = best.id;
      _selectedCache = best;
      rebuild();
      await persist();
      showSnack('سرور انتخاب شد: ${best.remark}');
      await toggleVpn();
    } finally {
      isFindingFastest = false;
      rebuild();
    }
  }

  // ---------------------------------------------------------------------------
  // نشانگر کیفیت زنده: پینگ سرور فعال هر ۳۰ ثانیه
  // ---------------------------------------------------------------------------

  void _startLivePing() {
    if (_livePingRunning) return;
    _livePingRunning = true;
    livePingMs = null;
    unawaited(_livePingLoop());
  }

  void _stopLivePing() {
    _livePingRunning = false;
    livePingMs = null;
  }

  /// پینگ فوری با لمس کاربر روی نشانگر پینگ.
  Future<void> refreshLivePing() async {
    if (!isConnected || livePingBusy) return;
    livePingBusy = true;
    rebuild();
    try {
      final ms = await engine
          .connectedDelay(pingTestUrl)
          .timeout(Duration(seconds: pingTimeoutSec));
      livePingMs = ms > 0 ? ms : -1;
    } catch (_) {
      livePingMs = -1;
      showSnack('پینگ از داخل تونل انجام نشد');
    } finally {
      livePingBusy = false;
      rebuild();
    }
  }

  Future<void> _livePingLoop() async {
    while (_livePingRunning) {
      await Future.delayed(const Duration(seconds: 30));
      if (!_livePingRunning || !isConnected) break;
      try {
        final ms = await engine
            .connectedDelay(pingTestUrl)
            .timeout(Duration(seconds: pingTimeoutSec));
        livePingMs = ms > 0 ? ms : -1;
      } catch (_) {
        livePingMs = -1;
      }
      rebuild();
    }
  }

  // ---------------------------------------------------------------------------
  // تست سرعت واقعی داخل تونل (دانلود فایل Cloudflare)
  // ---------------------------------------------------------------------------

  Future<void> runSpeedTest() async {
    if (!isConnected) {
      showSnack('برای تست سرعت ابتدا متصل شوید');
      return;
    }
    if (_speedTesting) return;
    _speedTesting = true;
    speedTestMbps = null;
    speedTestProgress = 0.0;
    _speedChunks = 0;
    rebuild();

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client
          .getUrl(Uri.parse(kSpeedTestUrl))
          .timeout(const Duration(seconds: 12));
      final resp = await req.close().timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) {
        throw 'کد پاسخ سرور: ${resp.statusCode}';
      }
      var received = 0;
      final sw = Stopwatch()..start();
      await for (final chunk in resp) {
        received += chunk.length;
        speedTestProgress = (received / 25000000).clamp(0.0, 1.0);
        if (++_speedChunks % 6 == 0) rebuild();
        if (sw.elapsedMilliseconds > 15000) break;
      }
      sw.stop();
      if (received > 100000 && sw.elapsedMilliseconds > 400) {
        speedTestMbps =
            received * 8 / (sw.elapsedMilliseconds / 1000) / 1000000.0;
        speedTestProgress = null;
        rebuild();
        showSnack('سرعت دانلود: ${speedTestMbps!.toStringAsFixed(1)} Mbps');
      } else {
        throw 'داده‌ی کافی دریافت نشد';
      }
    } catch (e) {
      speedTestMbps = null;
      speedTestProgress = null;
      rebuild();
      showSnack('تست سرعت ناموفق بود: $e');
    } finally {
      _speedTesting = false;
      client.close(force: true);
      rebuild();
    }
  }

  // ---------------------------------------------------------------------------
  // watcher شبکه: احیای تونل مرده بعد از جابه‌جایی شبکه + اتصال خودکار
  // ---------------------------------------------------------------------------

  Future<void> startNetworkWatcher() async {
    if (_networkWatchStarted) return;
    _networkWatchStarted = true;
    try {
      Connectivity().onConnectivityChanged.listen((results) {
        final list = results.toList();
        final r =
            list.isEmpty ? ConnectivityResult.none : list.first;
        unawaited(_onNetworkChanged(r));
      });
    } catch (_) {}
  }

  Future<void> _onNetworkChanged(ConnectivityResult r) async {
    if (r == ConnectivityResult.none) return;
    await Future.delayed(const Duration(seconds: 2));
    if (autoConnectUnsafe &&
        !isConnected &&
        !isConnecting &&
        !vpnBusy &&
        pendingTarget == null &&
        selectedServer != null) {
      await toggleVpn();
      return;
    }
    if (!isConnected) return;
    // تونل ممکن است بعد از جابه‌جایی Wi-Fi↔دیتا مرده باشد
    final alive = await ping.measureThroughTunnel(PingSettings(
      url: pingTestUrl,
      timeoutSec: 4,
      bestOfTwo: false,
      allowInsecure: allowInsecure,
    ));
    if (alive <= 0 && isConnected && !vpnBusy && pendingTarget == null) {
      showSnack('اتصال پس از تغییر شبکه قطع شده بود — در حال احیا…');
      await reconnectIfNeeded();
    }
  }

  // ---------------------------------------------------------------------------
  // import فایل باز‌شده با برنامه (Open with SHIN)
  // ---------------------------------------------------------------------------

  Future<void> consumePendingFileImport() async {
    try {
      final text =
          await kQuickControlsChannel.invokeMethod<String>(
              'takePendingFileImport');
      if (text != null && text.trim().isNotEmpty) {
        await processInput(text);
      }
    } catch (_) {}
  }
}
