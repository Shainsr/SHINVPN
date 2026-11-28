import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../../controller/app_controller.dart';
import '../../controller/instance.dart';
import '../../core/constants.dart';
import '../home/home_sheets.dart';
import '../theme.dart';
import '../usage_history_page.dart';
import 'advanced_settings_page.dart';
import 'apps_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: kMutedText,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _settingsCard(List<Widget> children, BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Divider(
                  height: 1,
                  indent: 56,
                  color: Theme.of(context).dividerColor),
          ],
        ],
      ),
    );
  }

  Widget _switchTile(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      secondary: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle,
              style: const TextStyle(fontSize: 11, color: kMutedText)),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: kMutedText)),
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: onTap,
    );
  }

  Future<void> _setSettingsPin(BuildContext context) async {
    final c = controller;
    final ctrl = TextEditingController(text: c.settingsPin);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('رمز قفل تنظیمات'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration:
              const InputDecoration(hintText: 'خالی بگذار تا حذف شود'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
    if (result == null) return;
    c.settingsPin = result;
    await c.storage.setValue('x_pin', result);
    c.rebuild();
    c.showSnack(result.isEmpty ? 'قفل تنظیمات حذف شد' : 'رمز تنظیمات ذخیره شد');
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final hasCustomRouting =
        c.customDirectIps.isNotEmpty || c.customDirectDomains.isNotEmpty;
    final accent = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تنظیمات'),
        actions: [
          // صندوق پیام‌ها — با نقطه‌ی خوانده‌نشده
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.mail_rounded, size: 22),
                tooltip: 'پیام‌ها و اعلان‌ها',
                onPressed: () => showInboxSheet(context),
              ),
              if (c.hasUnreadMessages || c.availableVersion.isNotEmpty)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: kAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            _sectionTitle('پوسته و ظاهر'),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: SegmentedButton<AppThemeModeSetting>(
                segments: const [
                  ButtonSegment(
                    value: AppThemeModeSetting.system,
                    label: Text('سیستم'),
                    icon: Icon(Icons.brightness_auto_rounded),
                  ),
                  ButtonSegment(
                    value: AppThemeModeSetting.dark,
                    label: Text('تیره'),
                    icon: Icon(Icons.dark_mode_rounded),
                  ),
                  ButtonSegment(
                    value: AppThemeModeSetting.amoled,
                    label: Text('سیاه'),
                    icon: Icon(Icons.contrast_rounded),
                  ),
                  ButtonSegment(
                    value: AppThemeModeSetting.light,
                    label: Text('روشن'),
                    icon: Icon(Icons.light_mode_rounded),
                  ),
                ],
                selected: {c.themeMode},
                onSelectionChanged: (val) => c.setTheme(val.first),
              ),
            ),
            const SizedBox(height: 8),
            // انتخاب رنگ accent (وقتی Material You خاموش است)
            Opacity(
              opacity: c.useMaterialYou ? 0.45 : 1.0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  children: [
                    const Text('رنگ برنامه',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    for (var i = 0; i < kAccentChoices.length; i++)
                      GestureDetector(
                        onTap: c.useMaterialYou
                            ? null
                            : () => c.updateSetting(
                                () => c.accentIndex = i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(kAccentChoices[i].$2),
                              border: Border.all(
                                color: c.accentIndex == i &&
                                        !c.useMaterialYou
                                    ? Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                    : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            _switchTile(
              context,
              icon: Icons.palette_rounded,
              iconColor: accent,
              title: 'رنگ هماهنگ با سیستم (Material You)',
              subtitle:
                  'روی اندروید ۱۲+ رنگ برنامه از والپیپر شما گرفته می‌شود',
              value: c.useMaterialYou,
              onChanged: (v) => c.updateSetting(() => c.useMaterialYou = v),
            ),
            _sectionTitle('اندازهٔ ظاهر برنامه'),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('کوچک')),
                  ButtonSegment(value: 1, label: Text('متوسط')),
                  ButtonSegment(value: 2, label: Text('بزرگ')),
                ],
                selected: {c.uiSizeLevel},
                onSelectionChanged: (v) => c.setUiSizeLevel(v.first),
              ),
            ),
            _sectionTitle('قابلیت‌های پیشرفته'),
            _settingsCard([
              _switchTile(
                context,
                icon: Icons.visibility_off_rounded,
                iconColor: accent,
                title: 'پنهان کردن سرورهای خراب',
                subtitle: 'سرورها حذف نمی‌شوند؛ فقط از لیست پنهان می‌شوند',
                value: c.hideDeadServers,
                onChanged: (v) async {
                  c.hideDeadServers = v;
                  await c.storage.setValue('x_hideDead', v);
                  c.rebuild();
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('پیش‌فرض')),
                    ButtonSegment(value: 1, label: Text('نام')),
                    ButtonSegment(value: 2, label: Text('پینگ')),
                  ],
                  selected: {c.serverSortMode},
                  onSelectionChanged: (v) async {
                    c.serverSortMode = v.first;
                    await c.storage.setValue('x_sortMode', v.first);
                    c.rebuild();
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Via Proxy GET')),
                    ButtonSegment(value: true, label: Text('Via Proxy HEAD')),
                  ],
                  selected: {c.pingHeadMode},
                  onSelectionChanged: (v) async {
                    c.pingHeadMode = v.first;
                    await c.storage.setValue('x_pingHead', v.first);
                    c.rebuild();
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'none', label: Text('بدون قانون آماده')),
                    ButtonSegment(value: 'iran', label: Text('ایران')),
                    ButtonSegment(value: 'russia', label: Text('روسیه')),
                  ],
                  selected: {c.routingPreset},
                  onSelectionChanged: (v) async {
                    c.routingPreset = v.first;
                    await c.storage.setValue('x_routingPreset', v.first);
                    await c.loadPresetRules();
                    c.rebuild();
                    await c.persist();
                  },
                ),
              ),
              _tile(
                context,
                icon: Icons.lock_outline_rounded,
                iconColor: accent,
                title: c.settingsPin.isEmpty
                    ? 'قفل تنظیمات با رمز'
                    : 'تغییر یا حذف رمز تنظیمات',
                onTap: () => _setSettingsPin(context),
              ),
              _tile(
                context,
                icon: Icons.save_alt_rounded,
                iconColor: accent,
                title: 'ذخیره پشتیبان در فایل',
                subtitle: 'فایل JSON در پوشه‌ی Download',
                onTap: c.exportBackupFile,
              ),
            ], context),
            _sectionTitle('حالت اتصال'),
            _settingsCard([
              Padding(
                padding: const EdgeInsets.all(12),
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                        value: false, label: Text('VPN (کل دستگاه)')),
                    ButtonSegment(value: true, label: Text('فقط پروکسی')),
                  ],
                  selected: {c.isProxyOnly},
                  onSelectionChanged: (v) =>
                      c.updateSetting(() => c.isProxyOnly = v.first),
                ),
              ),
            ], context),
            _sectionTitle('مسیریابی هوشمند و ترافیک'),
            _settingsCard([
              _tile(
                context,
                icon: Icons.cell_tower_rounded,
                iconColor: accent,
                title: 'پروفایل آماده اپراتورها',
                subtitle: 'تنظیم خودکار Fragment و DNS با یک لمس',
                onTap: () => showCarrierPresetSheet(context),
              ),
              _tile(
                context,
                icon: Icons.apps_rounded,
                iconColor: accent,
                title: 'برنامه‌های خارج از VPN (Split Tunneling)',
                subtitle: '${c.bypassApps.length} برنامه مستقیم وصل می‌شوند',
                onTap: () => openAppsPage(context),
              ),
              _switchTile(
                context,
                icon: Icons.flag_circle_rounded,
                iconColor: accent,
                title: 'بای‌پس ایران',
                subtitle:
                    'دامنه‌های .ir و رنج‌های روتینگ ایران مستقیم باز شوند',
                value: c.bypassIran,
                onChanged: (v) =>
                    c.updateSetting(() => c.bypassIran = v, reconnect: true),
              ),
              _tile(
                context,
                icon: Icons.alt_route_rounded,
                iconColor: accent,
                title: 'قوانین روتینگ سفارشی (Happ / لیست IP)',
                subtitle: hasCustomRouting
                    ? '${c.customDirectIps.length} رنج IP • ${c.customDirectDomains.length} دامنه'
                    : 'چسباندن متن happ://routing/add/... یا لیست IP',
                onTap: () => showCustomRoutingSheet(context),
              ),
              _switchTile(
                context,
                icon: Icons.block_rounded,
                iconColor: accent,
                title: 'مسدودساز تبلیغات و ردیاب‌ها (AdBlock)',
                subtitle: 'حذف تبلیغات درون‌برنامه‌ای و سایت‌ها با هسته Xray',
                value: c.enableAdBlock,
                onChanged: (v) =>
                    c.updateSetting(() => c.enableAdBlock = v, reconnect: true),
              ),
              _switchTile(
                context,
                icon: Icons.power_settings_new_rounded,
                iconColor: accent,
                title: 'اتصال خودکار پس از روشن شدن گوشی',
                subtitle: 'برقراری اتصال VPN بلافاصله بعد از ری‌استارت دستگاه',
                value: c.autoConnectOnBoot,
                onChanged: (v) =>
                    c.updateSetting(() => c.autoConnectOnBoot = v),
              ),
              _switchTile(
                context,
                icon: Icons.wifi_find_rounded,
                iconColor: accent,
                title: 'اتصال خودکار به شبکه',
                subtitle:
                    'وقتی به Wi-Fi یا دیتای موبایل وصل شدید، برنامه خودکار متصل شود',
                value: c.autoConnectUnsafe,
                onChanged: (v) =>
                    c.updateSetting(() => c.autoConnectUnsafe = v),
              ),
              _switchTile(
                context,
                icon: Icons.router_rounded,
                iconColor: accent,
                title: 'بای‌پس شبکهٔ محلی (LAN)',
                subtitle: 'ارتباط مستقیم با مودم و دستگاه‌های داخل خانه',
                value: c.bypassLan,
                onChanged: (v) =>
                    c.updateSetting(() => c.bypassLan = v, reconnect: true),
              ),
            ], context),
            _sectionTitle('سرور DNS ترجیحی'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in kDnsOptions)
                    ChoiceChip(
                      label: Text(
                        d == '94.140.14.14'
                            ? 'AdGuard DNS'
                            : d == '1.1.1.1'
                                ? 'Cloudflare (1.1.1.1)'
                                : d == '8.8.8.8'
                                    ? 'Google (8.8.8.8)'
                                    : d,
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: c.selectedDns == d,
                      onSelected: (_) => c.updateSetting(
                        () => c.selectedDns = d,
                        reconnect: true,
                      ),
                    ),
                ],
              ),
            ),
            _sectionTitle('تنظیمات اختصاصی'),
            _settingsCard([
              _tile(
                context,
                icon: Icons.tune_rounded,
                iconColor: accent,
                title: 'تنظیمات فوق پیشرفته موتور',
                subtitle: 'TLS Fragment، پایش سلامت، Mux و تست پینگ',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const AdvancedSettingsPage(),
                )),
              ),
              _tile(
                context,
                icon: Icons.file_upload_outlined,
                iconColor: accent,
                title: 'پشتیبان‌گیری از اطلاعات (Export)',
                subtitle: 'کپی کردن تمام سرورها و کانفیگ‌ها در کلیپ‌بورد',
                onTap: c.exportBackupClipboard,
              ),
              _tile(
                context,
                icon: Icons.file_download_outlined,
                iconColor: accent,
                title: 'بازیابی اطلاعات (Import Backup)',
                subtitle: 'بازگردانی اطلاعات از متن کپی‌شده',
                onTap: c.importBackupClipboard,
              ),
            ], context),
            _sectionTitle('امنیت'),
            _settingsCard([
              _switchTile(
                context,
                icon: Icons.fingerprint_rounded,
                iconColor: accent,
                title: 'قفل برنامه با اثر انگشت',
                subtitle:
                    'ورود به برنامه نیازمند تأیید بیومتریک یا PIN دستگاه می‌شود',
                value: c.lockWithBiometric,
                onChanged: (v) async {
                  if (v) {
                    // قبل از فعال‌سازی، دسترسی بیومتریک بررسی می‌شود
                    try {
                      final auth = LocalAuthentication();
                      final can = await auth.canCheckBiometrics;
                      final device = await auth.isDeviceSupported();
                      if (!(can || device)) {
                        if (context.mounted) {
                          controller.showSnack(
                              'قفل بیومتریک روی این دستگاه فعال نیست');
                        }
                        return;
                      }
                    } catch (_) {}
                  }
                  if (context.mounted) {
                    await controller
                        .updateSetting(() => c.lockWithBiometric = v);
                  }
                },
              ),
              _tile(
                context,
                icon: Icons.security_rounded,
                iconColor: accent,
                title: 'Kill Switch (قطع اینترنت بدون VPN)',
                subtitle:
                    'Always-on و Block without VPN را در تنظیمات VPN سیستم فعال کنید',
                trailing: const Icon(Icons.open_in_new_rounded, size: 16),
                onTap: () async {
                  try {
                    await kQuickControlsChannel
                        .invokeMethod('openVpnSettings');
                  } catch (_) {
                    controller.showSnack(
                        'باز کردن تنظیمات VPN ممکن نشد — دستی از Settings اندروید باز کنید');
                  }
                },
              ),
            ], context),
            _sectionTitle('اطلاعات و پشتیبانی'),
            _settingsCard([
              _tile(
                context,
                icon: Icons.bar_chart_rounded,
                iconColor: accent,
                title: 'نمودار مصرف داده',
                subtitle: 'مصرف ترافیک ۷ روز اخیر',
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const UsageHistoryPage())),
              ),
              _tile(
                context,
                icon: Icons.system_update_rounded,
                iconColor: accent,
                title: 'بررسی بروزرسانی برنامه',
                subtitle: 'نسخهٔ فعال: $kAppVersion',
                trailing: c.isCheckingUpdate
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
                onTap: () => c.checkForAppUpdate(),
              ),
              _tile(
                context,
                icon: Icons.memory_rounded,
                iconColor: accent,
                title: 'هستهٔ پردازشی Xray',
                subtitle: c.xrayLatestTag.isEmpty
                    ? c.coreVersion
                    : '${c.coreVersion}  •  آخرین نسخهٔ رسمی: ${c.xrayLatestTag}',
                trailing: const Icon(Icons.sync_rounded, size: 20),
                onTap: c.checkXrayCoreUpdate,
              ),
              _tile(
                context,
                icon: Icons.fingerprint_rounded,
                iconColor: accent,
                title: 'شناسه اختصاصی دستگاه (HWID)',
                subtitle: c.hwid,
                trailing: const Icon(Icons.copy_rounded, size: 18),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: c.hwid));
                  c.showSnack('شناسه HWID کپی شد');
                },
              ),
            ], context),
            _sectionTitle('منطقهٔ پاکسازی'),
            _settingsCard([
              _tile(
                context,
                icon: Icons.delete_sweep_rounded,
                iconColor: accent,
                title: 'حذف همه سرورها و بازنشانی کامل',
                subtitle: 'حذف تمامی سرورها، اشتراک‌ها و ریست به حالت اول',
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('پاکسازی کامل داده‌ها'),
                      content: const Text(
                          'آیا مطمئن هستید؟ همه سرورها و تنظیمات حذف خواهند شد.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('انصراف')),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('حذف همه'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await c.resetEverything();
                  }
                },
              ),
            ], context),
          ],
        ),
      ),
    );
  }
}
