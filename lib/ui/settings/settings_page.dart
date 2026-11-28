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

/// صفحهٔ تنظیمات — فقط موارد ساده و روزمره.
/// هر چیز فنی/حساس به صفحهٔ «تنظیمات پیشرفته» منتقل شده است.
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
            // ---------------- ظاهر ----------------
            _sectionTitle('ظاهر برنامه'),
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
                    value: AppThemeModeSetting.light,
                    label: Text('روشن'),
                    icon: Icon(Icons.light_mode_rounded),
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
                ],
                selected: {c.themeMode},
                onSelectionChanged: (val) => c.setTheme(val.first),
              ),
            ),
            const SizedBox(height: 8),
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
                            : () =>
                                c.updateSetting(() => c.accentIndex = i),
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
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Row(
                children: [
                  const Text('اندازهٔ متن',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('کوچک')),
                      ButtonSegment(value: 1, label: Text('متوسط')),
                      ButtonSegment(value: 2, label: Text('بزرگ')),
                    ],
                    selected: {c.uiSizeLevel},
                    onSelectionChanged: (v) => c.setUiSizeLevel(v.first),
                  ),
                ],
              ),
            ),

            // ---------------- امنیت ----------------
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
                icon: Icons.lock_outline_rounded,
                iconColor: accent,
                title: c.settingsPin.isEmpty
                    ? 'قفل تنظیمات با رمز'
                    : 'تغییر یا حذف رمز تنظیمات',
                onTap: () => _setSettingsPin(context),
              ),
            ], context),

            // ---------------- بروزرسانی و پشتیبان ----------------
            _sectionTitle('بروزرسانی و پشتیبان‌گیری'),
            _settingsCard([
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
                icon: Icons.save_alt_rounded,
                iconColor: accent,
                title: 'ذخیره پشتیبان در فایل',
                subtitle: 'فایل JSON در پوشه‌ی Download',
                onTap: c.exportBackupFile,
              ),
              _tile(
                context,
                icon: Icons.file_download_outlined,
                iconColor: accent,
                title: 'بازیابی اطلاعات از پشتیبان',
                subtitle: 'بازگردانی اطلاعات از متن کپی‌شده',
                onTap: c.importBackupClipboard,
              ),
            ], context),

            // ---------------- اطلاعات ----------------
            _sectionTitle('اطلاعات'),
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

            // ---------------- پیشرفته ----------------
            _sectionTitle('حرفه‌ای'),
            _settingsCard([
              _tile(
                context,
                icon: Icons.tune_rounded,
                iconColor: accent,
                title: 'تنظیمات پیشرفته',
                subtitle:
                    'اتصال و شبکه، مسیریابی، ضد فیلترینگ، تست پینگ و پاکسازی',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const AdvancedSettingsPage(),
                )),
              ),
            ], context),
          ],
        ),
      ),
    );
  }
}
