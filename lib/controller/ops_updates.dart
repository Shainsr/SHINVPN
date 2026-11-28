part of 'app_controller.dart';

extension UpdateOps on AppController {
  /// بررسی بروزرسانی برنامه از GitHub Releases.
  Future<void> checkForAppUpdate({bool silent = false}) async {
    if (isCheckingUpdate) return;
    isCheckingUpdate = true;
    rebuild();
    try {
      final info = await fetchLatestReleaseInfo();
      if (info == null) throw 'پاسخ نامعتبر از سرور';
      final tag = info['tag'] ?? '';
      final notes = info['notes'] ?? '';
      final apk = info['apk'] ?? '';
      final newer = tag.isNotEmpty && isNewerVersion(tag, kAppVersion);
      availableVersion = newer ? tag : '';
      availableApkUrl = apk;
      availableChangelog = notes;
      if (!silent) {
        if (newer) {
          showSnack('نسخهٔ جدید $tag موجود است — از صفحهٔ اصلی نصب کنید');
        } else {
          showSnack('برنامه به‌روز است ($kAppVersion)');
        }
      }
    } catch (_) {
      if (!silent) showSnack('بررسی بروزرسانی ناموفق بود');
    } finally {
      isCheckingUpdate = false;
      rebuild();
    }
  }

  /// دانلود APK نسخهٔ جدید و ارسال درخواست نصب به لایهٔ Native.
  Future<void> downloadAndInstall() async {
    if (availableApkUrl.isEmpty) {
      showSnack('فایل نصبی این نسخه پیدا نشد');
      return;
    }
    downloadStatus = 'در حال دانلود...';
    downloadProgress = null;
    rebuild();

    final client = HttpClient();
    final version = availableVersion.isEmpty ? 'latest' : availableVersion;
    try {
      final dir = Directory('${(await getTemporaryDirectory()).path}/updates');
      if (await dir.exists()) {
        await for (final f in dir.list()) {
          if (f is File) await f.delete();
        }
      } else {
        await dir.create(recursive: true);
      }
      final file = File('${dir.path}/shin-$version.apk');

      final req = await client.getUrl(Uri.parse(availableApkUrl));
      req.followRedirects = true;
      req.maxRedirects = 5;
      final resp = await req.close();
      if (resp.statusCode != 200) {
        throw 'کد پاسخ سرور: ${resp.statusCode}';
      }
      final total = resp.contentLength;
      var received = 0;
      final sink = file.openWrite();
      await for (final chunk in resp) {
        sink.add(chunk);
        received += chunk.length;
        downloadProgress = total > 0 ? received / total : null;
        downloadStatus = total > 0
            ? '${(received / total * 100).toStringAsFixed(0)}%  •  '
                '${fmtBytes(received)} از ${fmtBytes(total)}'
            : '${fmtBytes(received)} دانلود شده';
        rebuild();
      }
      await sink.close();
      if (total > 0 && received != total) {
        throw 'دانلود کامل نشد';
      }

      final result = await kQuickControlsChannel
          .invokeMethod<String>('installApk', {'path': file.path});
      if (result == 'permission') {
        showSnack('اجازهٔ نصب از این منبع را بدهید و دوباره تلاش کنید');
      }
    } catch (e) {
      showSnack('دانلود ناموفق بود: $e');
    } finally {
      client.close(force: true);
      downloadProgress = null;
      rebuild();
    }
  }

  /// مقایسهٔ نسخهٔ هستهٔ Xray داخلی با آخرین Release رسمی XTLS.
  Future<void> checkXrayCoreUpdate() async {
    if (isCheckingUpdate) return;
    isCheckingUpdate = true;
    rebuild();
    showSnack('در حال بررسی آخرین نسخه هسته Xray...');

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.getUrl(
        Uri.parse('https://api.github.com/repos/XTLS/Xray-core/releases/latest'),
      );
      req.headers.set('User-Agent', 'SHIN-Updater');
      final resp = await req.close().timeout(const Duration(seconds: 15));
      final body = await utf8.decoder.bind(resp).join();
      final data = jsonDecode(body);
      xrayLatestTag = (data['tag_name'] ?? 'نامشخص').toString();
      xrayLatestDate =
          (data['published_at'] ?? '').toString().split('T').first;
      rebuild();
      showSnack('آخرین نسخهٔ رسمی هسته: $xrayLatestTag');
    } catch (e) {
      showSnack('خطا در استعلام نسخه هسته: $e');
    } finally {
      client.close(force: true);
      isCheckingUpdate = false;
      rebuild();
    }
  }
}
