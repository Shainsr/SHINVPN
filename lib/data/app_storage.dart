import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/server_item.dart';
import '../models/subscription_item.dart';

/// لایهٔ ذخیره‌سازی برنامه.
///
/// * تنظیمات سبک → SharedPreferences (دسترسی هم‌زمان با کد Kotlin امن است).
/// * سرورها و اشتراک‌ها → یک فایل JSON در پوشهٔ app-support که انکود آن در
///   Isolate انجام می‌شود؛ با debounce نوشته می‌شود تا هر تغییر UI باعث
///   سریالایز چند مگابایتی روی UI thread نشود (باگ پرفورمنس نسخهٔ قبل).
/// * نسخه‌های قدیمی که سرورها را در SharedPreferences ذخیره می‌کردند، هنگام
///   اولین اجرا به‌صورت خودکار منتقل و کلیدهای قدیمی پاک می‌شوند.
class AppStorage {
  AppStorage._();

  static final AppStorage instance = AppStorage._();

  SharedPreferences? _prefs;
  File? _dataFile;

  /// دریافت فوراً قابل‌انتظار — فقط پس از [init] معتبر است.
  SharedPreferences get prefsSync => _prefs!;

  Future<SharedPreferences> get prefs async =>
      _prefs ??= await SharedPreferences.getInstance();

  Timer? _debounce;
  Future<void>? _pendingWrite;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    try {
      final dir = await getApplicationSupportDirectory();
      _dataFile = File('${dir.path}/shin_data.json');
    } catch (_) {
      _dataFile = null;
    }
  }

  // ---- سرورها و اشتراک‌ها -------------------------------------------------

  /// خواندن داده‌ها: اول از فایل، در نبود آن از SharedPreferences قدیمی.
  Future<(List<ServerItem>, List<SubscriptionItem>, bool migrated)>
      loadData() async {
    final prefs = prefsSync;
    final servers = <ServerItem>[];
    final subs = <SubscriptionItem>[];
    var migrated = false;

    final file = _dataFile;
    if (file != null && await file.exists()) {
      try {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map) {
          final rawServers = decoded['servers'];
          final rawSubs = decoded['subscriptions'];
          if (rawServers is List) {
            for (final e in rawServers) {
              try {
                if (e is Map) servers.add(ServerItem.fromJson(JsonMap.from(e)));
              } catch (_) {}
            }
          }
          if (rawSubs is List) {
            for (final e in rawSubs) {
              try {
                if (e is Map) {
                  subs.add(SubscriptionItem.fromJson(JsonMap.from(e)));
                }
              } catch (_) {}
            }
          }
        }
      } catch (_) {}
    }

    if (servers.isEmpty && subs.isEmpty) {
      // مهاجرت از کلیدهای نسخهٔ ۱٫۱٫۰
      for (final e in prefs.getStringList('saved_servers_list') ?? const []) {
        try {
          servers.add(ServerItem.fromJson(JsonMap.from(jsonDecode(e))));
        } catch (_) {}
      }
      for (final e in prefs.getStringList('saved_subs_list') ?? const []) {
        try {
          subs.add(SubscriptionItem.fromJson(JsonMap.from(jsonDecode(e))));
        } catch (_) {}
      }
      migrated = servers.isNotEmpty || subs.isNotEmpty;
      if (migrated) {
        await prefs.remove('saved_servers_list');
        await prefs.remove('saved_subs_list');
      }
    }
    return (servers, subs, migrated);
  }

  /// زمان‌بندی ذخیرهٔ داده‌ها (debounce پیش‌فرض ۷۰۰ms).
  void scheduleDataSave(
    List<ServerItem> servers,
    List<SubscriptionItem> subs, {
    Duration delay = const Duration(milliseconds: 700),
  }) {
    _debounce?.cancel();
    _debounce = Timer(delay, () => saveDataNow(servers, subs));
  }

  /// ذخیرهٔ فوری: انکود در Isolate و نوشتن اتمیک (tmp + rename).
  Future<void> saveDataNow(
    List<ServerItem> servers,
    List<SubscriptionItem> subs,
  ) async {
    _debounce?.cancel();
    _debounce = null;
    final file = _dataFile;
    if (file == null) return;
    final payload = await compute(_encodeDataFile, (
      servers.map((e) => e.toJson()).toList(),
      subs.map((e) => e.toJson()).toList(),
    ));
    Future<void> write() async {
      try {
        final tmp = File('${file.path}.tmp');
        await tmp.writeAsString(payload, flush: true);
        try {
          await File('${file.path}.bak').delete();
        } catch (_) {}
        if (await file.exists()) await file.rename('${file.path}.bak');
        await tmp.rename(file.path);
      } catch (_) {}
    }
    _pendingWrite = _pendingWrite?.then((_) => write()) ?? write();
    await _pendingWrite;
  }

  /// انتظار برای نوشتن‌های در جریان (مثلاً قبل از خروج).
  Future<void> flush() => _pendingWrite ?? Future.value();

  /// انکود فایل داده در Isolate جدا تا UI در لیست‌های بزرگ هنگ نکند.
  static String _encodeDataFile(
    (List<Map<String, dynamic>>, List<Map<String, dynamic>>) data,
  ) {
    final (serverMaps, subMaps) = data;
    return jsonEncode({
      'servers': serverMaps,
      'subscriptions': subMaps,
    });
  }

  // ---- تنظیمات ------------------------------------------------------------

  bool getBool(String key, {bool fallback = false}) =>
      _prefs?.getBool(key) ?? fallback;

  int getInt(String key, {int fallback = 0}) =>
      _prefs?.getInt(key) ?? fallback;

  String getString(String key, {String fallback = ''}) =>
      _prefs?.getString(key) ?? fallback;

  List<String> getStringList(String key) =>
      _prefs?.getStringList(key) ?? const <String>[];

  Future<void> setValue(String key, Object value) async {
    final p = await prefs;
    if (value is bool) {
      await p.setBool(key, value);
    } else if (value is int) {
      await p.setInt(key, value);
    } else if (value is double) {
      await p.setDouble(key, value);
    } else if (value is String) {
      await p.setString(key, value);
    } else if (value is List<String>) {
      await p.setStringList(key, value);
    }
  }

  Future<void> remove(String key) async => (await prefs).remove(key);
}
