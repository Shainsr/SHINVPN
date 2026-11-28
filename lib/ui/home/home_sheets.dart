import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../controller/app_controller.dart';
import '../../controller/instance.dart';
import '../../models/server_item.dart';
import '../../core/routing_presets.dart';
import '../../models/subscription_item.dart';
import '../../parsing/import_engine.dart';
import '../settings/settings_entry.dart';
import '../theme.dart';
import '../usage_history_page.dart';

/// نمایش sheet گزارش آخرین import (در صورت وجود) و پاک کردن آن.
Future<void> showReportIfAny(BuildContext context) async {
  final pending = controller.lastImportReport;
  if (pending == null) return;
  controller.lastImportReport = null;
  final (String title, ImportReport report) = pending;
  await showReportSheet(context, title, report);
}

Future<void> _sheet(BuildContext context, Widget child,
    {bool isScrollControlled = false, EdgeInsets padding = const EdgeInsets.fromLTRB(20, 4, 20, 20)}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: padding,
      child: child,
    ),
  );
}

Widget sheetHeader(IconData icon, Color color, String title, [String? subtitle]) {
  return Row(
    children: [
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: color),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            if (subtitle != null)
              Text(subtitle,
                  style: const TextStyle(fontSize: 12, color: kMutedText)),
          ],
        ),
      ),
    ],
  );
}

Widget kvRow(String k, String v) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Text(k,
            style: const TextStyle(fontSize: 12, color: kMutedText)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            v,
            textAlign: TextAlign.end,
            textDirection: TextDirection.ltr,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// انتخاب روش افزودن
// ---------------------------------------------------------------------------

Future<void> showAddChooser(BuildContext context) async {
  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.qr_code_scanner_rounded),
          title: const Text('اسکن QR Code با دوربین'),
          subtitle: const Text('اسکن بارکد سرور یا اشتراک از صفحه دیگر'),
          onTap: () {
            Navigator.pop(context);
            controller.scanQrFromCamera();
          },
        ),
        ListTile(
          leading: const Icon(Icons.content_paste_rounded),
          title: const Text('وارد کردن از کلیپ‌بورد'),
          subtitle:
              const Text('لینک سرور، اشتراک یا روتینگ کپی‌شده را اضافه کن'),
          onTap: () {
            Navigator.pop(context);
            controller.importFromClipboard().then((_) async {
              if (context.mounted) await showReportIfAny(context);
            });
          },
        ),
        ListTile(
          leading: const Icon(Icons.edit_note_rounded),
          title: const Text('افزودن دستی'),
          subtitle: const Text('لینک یا JSON را خودت وارد کن'),
          onTap: () {
            Navigator.pop(context);
            showAddSheet(context);
          },
        ),
      ],
    ),
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
  );
}

// ---------------------------------------------------------------------------
// افزودن دستی
// ---------------------------------------------------------------------------

Future<void> showAddSheet(BuildContext context) async {
  final textCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final fallbackCtrl = TextEditingController();
  await _sheet(
    context,
    Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: kAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child:
                      const Icon(Icons.add_link_rounded, color: kAccent),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'افزودن سرور، اشتراک یا روتینگ',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'لینک vless، vmess، trojan، ss، socks، لینک اشتراک، JSON یا قوانین happ://routing/add/... را بچسبانید.',
              style: TextStyle(color: kMutedText, fontSize: 12),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: textCtrl,
              minLines: 3,
              maxLines: 6,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                hintText: 'vless://... یا https://... یا happ://routing/...',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.content_paste_rounded),
                  tooltip: 'چسباندن از کلیپ‌بورد',
                  onPressed: () async {
                    final d = await Clipboard.getData(Clipboard.kTextPlain);
                    if (d?.text != null) textCtrl.text = d!.text!.trim();
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: const Text('تنظیمات بیشتر',
                  style: TextStyle(fontSize: 13, color: kMutedText)),
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'نام دلخواه (اختیاری)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fallbackCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'لینک جایگزین (اختیاری)',
                    hintText: 'https://backup-domain.com/sub/...',
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check_rounded),
              label: const Text('افزودن'),
              onPressed: () {
                final t = textCtrl.text;
                final n = nameCtrl.text;
                final fb = fallbackCtrl.text;
                if (t.trim().isEmpty) return;
                Navigator.pop(context);
                controller
                    .processInput(t, name: n, fallbackUrl: fb)
                    .then((_) async {
                  if (context.mounted) await showReportIfAny(context);
                });
              },
            ),
          ],
        ),
      ),
    ),
    isScrollControlled: true,
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
  );
}

// ---------------------------------------------------------------------------
// گزارش پردازش import
// ---------------------------------------------------------------------------

Future<void> showReportSheet(
    BuildContext context, String title, ImportReport r) async {
  final lines = <String>[];
  if (r.added > 0) lines.add('✅ ${r.added} سرور با موفقیت خوانده شد');
  if (r.failed > 0) {
    lines.add('⚠️ ${r.failed} لینک ناقص بود یا قابل پردازش نبود');
  }
  if (r.unsupported.isNotEmpty) {
    final parts = r.unsupported.entries
        .map((e) => '${e.key} (${e.value})')
        .join('، ');
    lines.add('🚫 پروتکل خارج از هسته Xray: $parts');
  }
  if (r.looksLikeHtml) {
    lines.add(
        '🌐 سرور یک صفحهٔ وب (HTML) برگرداند. لینک اشتباه است یا نیاز به ثبت HWID دارد.');
  }
  if (r.looksLikeClash) {
    lines.add(
        '📄 خروجی به فرمت Clash است. لطفاً لینک استاندارد V2Ray/Xray یا Base64 وارد کنید.');
  }
  if (r.httpStatus != 0 && r.httpStatus != 200 && r.added == 0) {
    lines.add('❌ کد پاسخ سرور: ${r.httpStatus}');
  }
  if (lines.isEmpty) lines.add('داده‌ای برای نمایش نیست');

  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sheetHeader(Icons.fact_check_rounded, kAccent, 'گزارش پردازش', title),
        const SizedBox(height: 14),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child:
                Text(l, style: const TextStyle(fontSize: 13, height: 1.6)),
          ),
        if (r.rawPreview.isNotEmpty && r.added == 0) ...[
          const SizedBox(height: 6),
          const Text('پیش‌نمایش پاسخ دریافتی:',
              style: TextStyle(color: kMutedText, fontSize: 12)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              r.rawPreview,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                  fontSize: 11, fontFamily: 'monospace'),
            ),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: () => Navigator.pop(context),
          child: const Text('متوجه شدم'),
        ),
      ],
    ),
    isScrollControlled: true,
  );
}

// ---------------------------------------------------------------------------
// روتینگ سفارشی
// ---------------------------------------------------------------------------

Future<void> showCustomRoutingSheet(BuildContext context) async {
  final c = controller;
  final has = c.customDirectIps.isNotEmpty || c.customDirectDomains.isNotEmpty;
  final textCtrl = TextEditingController();
  await _sheet(
    context,
    Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sheetHeader(
              Icons.alt_route_rounded,
              kAccent,
              'قوانین روتینگ سفارشی (بای‌پس مستقیم)',
              has
                  ? 'فعال: ${c.customDirectIps.length} رنج IP و ${c.customDirectDomains.length} دامنه'
                  : 'فعلاً قانونی وارد نشده است',
            ),
            const SizedBox(height: 10),
            const Text(
              'متن happ://routing/add/... یا لیست CIDR آی‌پی‌ها و دامنه‌ها را اینجا بچسبانید تا بدون عبور از فیلترشکن و مستقیم باز شوند.',
              style: TextStyle(fontSize: 12, color: kMutedText, height: 1.6),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              minLines: 4,
              maxLines: 7,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                hintText: 'happ://routing/add/eyJ... یا 2.144.0.0/14',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.content_paste_rounded),
                  tooltip: 'چسباندن از کلیپ‌بورد',
                  onPressed: () async {
                    final d = await Clipboard.getData(Clipboard.kTextPlain);
                    if (d?.text != null) {
                      textCtrl.text = d!.text!.trim();
                    }
                  },
                ),
              ),
            ),
            const _RoutingPresetsList(),
            const SizedBox(height: 14),
            Row(
              children: [
                if (has) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kAccent,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('پاک کردن'),
                      onPressed: () async {
                        Navigator.pop(context);
                        await c.clearRoutingRules();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('ذخیره و اعمال'),
                    onPressed: () async {
                      final raw = textCtrl.text.trim();
                      if (raw.isEmpty) return;
                      final ok = await c.applyRoutingText(raw);
                      if (ok && context.mounted) Navigator.pop(context);
                      if (!ok) c.showSnack('متن واردشده قابل شناسایی نبود');
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    isScrollControlled: true,
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
  );
}

// ---------------------------------------------------------------------------
// اکشن‌های سریع (Long-press روی دکمهٔ پاور)
// ---------------------------------------------------------------------------

Future<void> showQuickActionsSheet(BuildContext context) async {
  final c = controller;
  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sheetHeader(Icons.bolt_rounded, kAccent, 'اکشن‌های سریع'),
        const SizedBox(height: 8),
        ListTile(
          leading: const Icon(Icons.bolt_rounded, color: kAccent),
          title: const Text('اتصال هوشمند'),
          subtitle: const Text('سریع‌ترین سرور را انتخاب و وصل می‌کند'),
          onTap: () {
            Navigator.pop(context);
            c.smartConnect();
          },
        ),
        if (c.isConnected)
          ListTile(
            leading: const Icon(Icons.speed_rounded),
            title: const Text('تست سرعت'),
            onTap: () {
              Navigator.pop(context);
              c.runSpeedTest();
            },
          ),
        ListTile(
          leading: const Icon(Icons.bedtime_rounded),
          title: const Text('تایمر خواب'),
          onTap: () {
            Navigator.pop(context);
            showSleepTimerSheet(context);
          },
        ),
        ListTile(
          leading: const Icon(Icons.bar_chart_rounded),
          title: const Text('نمودار مصرف'),
          onTap: () {
            Navigator.pop(context);
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const UsageHistoryPage()));
          },
        ),
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) => ListTile(
            leading: Icon(
              controller.hideServerList
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
            ),
            title: Text(controller.hideServerList
                ? 'نمایش سرورها'
                : 'مخفی کردن سرورها'),
            onTap: () {
              controller.updateSetting(
                () => controller.hideServerList = !controller.hideServerList,
              );
            },
          ),
        ),
        ListTile(
          leading: const Icon(Icons.mail_rounded),
          title: const Text('پیام‌ها و اعلان‌ها'),
          onTap: () {
            Navigator.pop(context);
            showInboxSheet(context);
          },
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// تایمر خواب
// ---------------------------------------------------------------------------

Future<void> showSleepTimerSheet(BuildContext context) async {
  const options = <int>[15, 30, 60, 120];
  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sheetHeader(
          Icons.bedtime_rounded,
          kAccent,
          'تایمر قطع خودکار',
          'اتصال بعد از زمان انتخابی قطع می‌شود',
        ),
        const SizedBox(height: 14),
        for (final m in options)
          ListTile(
            leading: const Icon(Icons.timer_rounded),
            title: Text('$m دقیقه'),
            onTap: () {
              Navigator.pop(context);
              controller.startSleepTimer(Duration(minutes: m));
              controller.showSnack('قطع خودکار بعد از $m دقیقه');
            },
          ),
        if (controller.hasSleepTimer)
          ListTile(
            leading: const Icon(Icons.timer_off_rounded, color: kAccent),
            title: const Text('لغو تایمر'),
            onTap: () {
              Navigator.pop(context);
              controller.cancelSleepTimer();
            },
          ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// پروفایل اپراتورها
// ---------------------------------------------------------------------------

Future<void> showCarrierPresetSheet(BuildContext context) async {
  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sheetHeader(
          Icons.cell_tower_rounded,
          kAccent,
          'پروفایل آماده اپراتورها',
          'تنظیم خودکار Fragment و DNS با یک لمس',
        ),
        const SizedBox(height: 14),
        ListTile(
          leading:
              const Icon(Icons.sim_card_rounded, color: kAccent),
          title: const Text('همراه اول (MCI)'),
          subtitle:
              const Text('Fragment: tlshello (10-20) • DNS: 1.1.1.1'),
          onTap: () {
            Navigator.pop(context);
            controller.applyCarrierPreset('mci');
          },
        ),
        ListTile(
          leading:
              const Icon(Icons.sim_card_rounded, color: kAccent),
          title: const Text('ایرانسل (Irancell)'),
          subtitle: const Text('Fragment: قوی (1-3) • DNS: 8.8.8.8'),
          onTap: () {
            Navigator.pop(context);
            controller.applyCarrierPreset('irancell');
          },
        ),
        ListTile(
          leading: const Icon(Icons.wifi_rounded, color: kAccent),
          title: const Text('وای‌فای / مخابرات (Wi-Fi)'),
          subtitle:
              const Text('Fragment: خاموش • DNS: 1.1.1.1'),
          onTap: () {
            Navigator.pop(context);
            controller.applyCarrierPreset('wifi');
          },
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// صندوق پیام‌ها
// ---------------------------------------------------------------------------

Future<void> showInboxSheet(BuildContext context) async {
  final c = controller;
  c.hasUnreadMessages = false;
  c.rebuild();
  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sheetHeader(
          Icons.mail_outline_rounded,
          kAccent,
          'صندوق پیام‌ها و اعلان‌ها',
          'وضعیت آپدیت‌ها، اشتراک و هشدارها',
        ),
        const SizedBox(height: 14),
        ListTile(
          leading: const Icon(Icons.bar_chart_rounded, color: kAccent),
          title: const Text('نمودار مصرف داده'),
          subtitle: const Text('مصرف ترافیک ۷ روز اخیر'),
          trailing: const Icon(Icons.chevron_right_rounded, size: 18),
          onTap: () {
            Navigator.pop(context);
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const UsageHistoryPage()));
          },
        ),
        if (c.availableVersion.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.system_update_rounded,
                color: kAccent),
            title: Text('نسخه جدید ${c.availableVersion} آماده نصب است'),
            trailing: TextButton(
              onPressed: () {
                Navigator.pop(context);
                showDownloadSheet(context);
              },
              child: const Text('نصب'),
            ),
          ),
        if (c.inbox.isEmpty && c.availableVersion.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'هیچ پیام جدیدی وجود ندارد.',
              textAlign: TextAlign.center,
              style: TextStyle(color: kMutedText),
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: c.inbox.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final m = c.inbox[i];
                return ListTile(
                  title: Text(m['title'] ?? '',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  subtitle: Text(m['body'] ?? '',
                      style: const TextStyle(fontSize: 12)),
                  trailing: Text(m['time'] ?? '',
                      style: const TextStyle(
                          fontSize: 11, color: kMutedText)),
                );
              },
            ),
          ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// اشتراک‌گذاری QR
// ---------------------------------------------------------------------------

Future<void> showQrShareSheet(
    BuildContext context, String title, String subtitle, String payload) async {
  if (payload.trim().isEmpty) {
    controller.showSnack('داده‌ای برای ساخت QR Code وجود ندارد');
    return;
  }
  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sheetHeader(Icons.qr_code_2_rounded, kAccent, title, subtitle),
        const SizedBox(height: 18),
        Center(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: QrImageView(
              data: payload,
              version: QrVersions.auto,
              size: 220,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          icon: const Icon(Icons.copy_rounded),
          label: const Text('کپی متن لینک'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: payload));
            Navigator.pop(context);
            controller.showSnack('لینک کپی شد');
          },
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// ویرایش JSON سرور
// ---------------------------------------------------------------------------

Future<void> showJsonEditorSheet(
    BuildContext context, ServerItem server) async {
  String prettyJson = server.fullJsonConfig;
  try {
    final decoded = jsonDecode(server.fullJsonConfig);
    prettyJson = const JsonEncoder.withIndent('  ').convert(decoded);
  } catch (_) {}

  final jsonCtrl = TextEditingController(text: prettyJson);
  final remarkCtrl = TextEditingController(text: server.remark);

  await _sheet(
    context,
    Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          sheetHeader(Icons.data_object_rounded, kAccent, 'کانفیگ سرور',
              'ویرایش JSON هستهٔ Xray'),
          const SizedBox(height: 14),
          TextField(
            controller: remarkCtrl,
            decoration: const InputDecoration(labelText: 'نام سرور'),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 260,
            child: TextField(
              controller: jsonCtrl,
              maxLines: null,
              expands: true,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('کپی'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: jsonCtrl.text));
                    controller.showSnack('کانفیگ JSON کپی شد');
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('ذخیره'),
                  onPressed: () {
                    try {
                      final parsed = jsonDecode(jsonCtrl.text);
                      if (parsed is! Map) {
                        throw const FormatException('JSON باید یک شیء باشد');
                      }
                      server.remark = remarkCtrl.text.trim().isEmpty
                          ? server.remark
                          : remarkCtrl.text.trim();
                      server.fullJsonConfig = jsonEncode(parsed);
                      controller.rebuild();
                      controller.persist();
                      Navigator.pop(context);
                      controller.showSnack('تغییرات کانفیگ ذخیره شد');
                    } catch (e) {
                      controller.showSnack('خطای سینتکس JSON: $e');
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
    isScrollControlled: true,
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
  );
}

// ---------------------------------------------------------------------------
// اکشن‌های سرور (لانگ‌پرس)
// ---------------------------------------------------------------------------

Future<void> showServerActionsSheet(
    BuildContext context, ServerItem server) async {
  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: Text(
            server.remark,
            style: const TextStyle(
                fontWeight: FontWeight.bold, fontSize: 13),
          ),
          subtitle: Text(
            '${server.protocol} • ${server.subName}',
            style: const TextStyle(fontSize: 10),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.qr_code_2_rounded),
          title: const Text('نمایش QR Code سرور'),
          onTap: () {
            Navigator.pop(context);
            final payload = server.rawUrl.isNotEmpty
                ? server.rawUrl
                : server.fullJsonConfig;
            showQrShareSheet(context, 'QR Code سرور', server.remark, payload);
          },
        ),
        ListTile(
          leading: const Icon(Icons.edit_note_rounded),
          title: const Text('مشاهده و ویرایش کانفیگ JSON'),
          onTap: () {
            Navigator.pop(context);
            showJsonEditorSheet(context, server);
          },
        ),
        if (server.rawUrl.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.link_rounded),
            title: const Text('کپی لینک سرور'),
            onTap: () {
              Clipboard.setData(ClipboardData(text: server.rawUrl));
              Navigator.pop(context);
              controller.showSnack('لینک سرور کپی شد');
            },
          ),
        ListTile(
          leading: const Icon(Icons.speed_rounded),
          title: const Text('تست پینگ این سرور'),
          onTap: () {
            Navigator.pop(context);
            controller.pingSingleServer(server);
          },
        ),
        ListTile(
          leading: const Icon(Icons.delete_outline_rounded, color: kAccent),
          title:
              const Text('حذف سرور', style: TextStyle(color: kAccent)),
          onTap: () {
            Navigator.pop(context);
            controller.deleteServer(server);
          },
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// بازهٔ آپدیت خودکار اشتراک
// ---------------------------------------------------------------------------

Future<void> showIntervalSheet(
    BuildContext context, SubscriptionItem sub) async {
  const options = <int>[1, 3, 6, 12, 24];
  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Padding(
          padding: EdgeInsets.all(12),
          child: Text('زمان آپدیت خودکار اشتراک',
              style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        for (final h in options)
          ListTile(
            title: Text('هر $h ساعت'),
            trailing: sub.updateIntervalHours == h
                ? const Icon(Icons.check_rounded)
                : null,
            onTap: () {
              Navigator.pop(context);
              sub.updateIntervalHours = h;
              controller.rebuild();
              controller.persist();
              controller.showSnack('آپدیت خودکار: هر $h ساعت');
            },
          ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// دانلود و نصب بروزرسانی
// ---------------------------------------------------------------------------

Future<void> showDownloadSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isDismissible: true,
    enableDrag: true,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              controller.downloadStatus.isEmpty
                  ? 'دانلود نسخهٔ ${controller.availableVersion.isEmpty ? 'جدید' : controller.availableVersion}'
                  : controller.downloadStatus,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: controller.downloadProgress,
              minHeight: 8,
            ),
            const SizedBox(height: 12),
            if (controller.downloadProgress == null &&
                controller.availableApkUrl.isNotEmpty)
              FilledButton.icon(
                icon: const Icon(Icons.download_rounded),
                label: const Text('شروع دانلود'),
                onPressed: () => controller.downloadAndInstall(),
              ),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// شیت اطلاعات عمومی (برای هستهٔ Xray و …)
// ---------------------------------------------------------------------------

Future<void> showInfoSheet(
  BuildContext context, {
  required IconData icon,
  required Color color,
  required String title,
  required Widget body,
  required List<Widget> actions,
}) async {
  await _sheet(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sheetHeader(icon, color, title),
        const SizedBox(height: 16),
        body,
        const SizedBox(height: 18),
        Row(
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: actions[i]),
            ],
          ],
        ),
      ],
    ),
    isScrollControlled: true,
  );
}

// ---------------------------------------------------------------------------
// ورود به صفحهٔ تنظیمات (با قفل PIN)
// ---------------------------------------------------------------------------

Future<void> openSettings(BuildContext context) async {
  if (!await ensureSettingsUnlocked(context)) return;
  if (!context.mounted) return;
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const SettingsPage()),
  );
}

Future<bool> ensureSettingsUnlocked(BuildContext context) async => true;

/// فهرست قوانین روتینگ آماده؛ همه به‌صورت پیش‌فرض خاموش‌اند.
class _RoutingPresetsList extends StatefulWidget {
  const _RoutingPresetsList();

  @override
  State<_RoutingPresetsList> createState() => _RoutingPresetsListState();
}

class _RoutingPresetsListState extends State<_RoutingPresetsList> {
  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 6, bottom: 2),
          child: Text('قوانین آماده',
              style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        const Text(
          'Domain strategy: IPIfNonMatch • همه‌ی قوانین به‌صورت پیش‌فرض خاموش',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
        for (final p in kRoutingPresets)
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(p.name, style: const TextStyle(fontSize: 13)),
            subtitle: Text(
              p.summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            value: c.enabledRoutingPresets.contains(p.id),
            onChanged: (v) async {
              await c.setRoutingPreset(p.id, v);
              if (mounted) setState(() {});
            },
          ),
      ],
    );
  }
}
