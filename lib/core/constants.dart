import 'package:flutter/services.dart';

/// اشتراک‌گذاری نوع‌های عمومی بین لایه‌ها.
typedef JsonMap = Map<String, dynamic>;
typedef StringMap = Map<String, String>;
typedef IntMap = Map<String, int>;

/// کانال ارتباطی Dart ↔ Kotlin (ویجت، Quick Settings، نصب APK، اسکن QR).
const MethodChannel kQuickControlsChannel =
    MethodChannel('io.shainvpn.client/quick_controls');

/// نسخهٔ فعلی برنامه؛ در CI از طریق --dart-define تزریق می‌شود.
const String kAppVersion =
    String.fromEnvironment('APP_VERSION', defaultValue: '1.4.0');

const String kUpdateRepo = 'Shainsr/happvpn';

const String kDefaultPingUrl = 'https://www.gstatic.com/generate_204';

/// فایل ۲۵ مگابایتی برای تست سرعت داخل تونل.
const String kSpeedTestUrl =
    'https://speed.cloudflare.com/__down?bytes=25000000';

/// User-Agentهای امتحان‌شده به ترتیب برای دریافت اشتراک.
final List<String> kUserAgents = [
  'SHIN/$kAppVersion (Android; Xray/26.10.31)',
  'v2rayNG/1.9.12',
  'SHIN/$kAppVersion (Android)',
];

const List<String> kDnsOptions = [
  '1.1.1.1',
  '8.8.8.8',
  '9.9.9.9',
  '94.140.14.14',
  '208.67.222.222',
];

const List<String> kSupportedSchemes = [
  'vless',
  'vmess',
  'trojan',
  'ss',
  'socks',
  'socks5',
];

/// ضریب بزرگ‌نمایی متن برای سه سطح اندازهٔ رابط (کوچک، متوسط، بزرگ).
const List<double> kUiScaleFactors = [0.85, 1.0, 1.15];

/// پالت رنگ‌های accent قابل انتخاب (نام، ARGB).
const List<(String, int)> kAccentChoices = [
  ('بنفش', 0xFF4F46E5),
  ('آبی', 0xFF2563EB),
  ('سبز', 0xFF10B981),
  ('نارنجی', 0xFFF59E0B),
  ('صورتی', 0xFFEC4899),
];

enum PingMode { real }

extension PingModeLabel on PingMode {
  String get label => 'پینگ واقعی';
}

/// amoled = تیرهٔ سیاهِ خالص برای پنل‌های OLED.
enum AppThemeModeSetting { system, dark, light, amoled }

// ---------------------------------------------------------------------------
// فیلتر برنامه‌های ایرانی برای Split Tunneling خودکار
// ---------------------------------------------------------------------------

const Set<String> kIranianPackages = {
  'ir.nasim',
  'ir.divar',
  'com.bama.consumer',
  'com.farsitel.bazaar',
  'com.bazambazi',
  'com.samanpr.blu',
  'daal.co',
  'com.bmelat.mobile',
  'com.aparat',
  'cab.snapp.passenger.play',
};

const List<String> kIranianBankWords = [
  'بانک', 'بام', 'سکه', 'ویپاد', 'وپاد', 'فراز', 'همراه بانک', 'ملی', 'ملت',
  'سپه', 'صادرات', 'تجارت', 'پاسارگاد', 'ایران زمین', 'دی جت', 'بلو',
  'همراه کارت', 'آپ', 'قبضینو', 'بانکینو', 'شهر', 'کشاورزی',
  'مسکن', 'توسعه', 'رفاه', 'اقتصاد نوین', 'پست بانک', 'سامان', 'سینا',
  'آینده', 'کارآفرین', 'گردشگری', 'خاورمیانه', 'دی', 'ایران',
  'bank', 'Bank',
];

bool isIranianBankLabel(String name) {
  final n = name.toLowerCase();
  return kIranianBankWords.any((w) => n.contains(w.toLowerCase()));
}

bool isIranianPackage(String pkg) {
  final p = pkg.toLowerCase();
  return p.startsWith('ir.') ||
      p.startsWith('cab.snapp.') ||
      kIranianPackages.contains(p);
}

// ---------------------------------------------------------------------------
// قوانین روتینگ پیش‌فرض ایران — در اولین اجرا یا پس از ریست خودکار لود می‌شود
// ---------------------------------------------------------------------------

const String kBuiltinIranRoutingLink =
    'happ://routing/add/eyJSZW1vdGVETlNUeXBlIjoiRG9IIiwiTGFzdFVwZGF0ZWQiOjE3NTE3OTg1ODAsIkRpcmVjdElwIjpbImdlb2lwOklSIiwiZ2VvaXA6UFJJVkFURSIsIjEwLjAuMC4wXC84IiwiMTAwLjY0LjAuMFwvMTAiLCIxNzIuMTYuMC4wXC8xMiIsIjE5Mi4xNjguMC4wXC8xNiIsIjE2OS4yNTQuMC4wXC8xNiIsIjIyNC4wLjAuMFwvNCIsIjI1NS4yNTUuMjU1LjI1NSJdLCJGYWtlRG5zIjpmYWxzZSwiRG9tZXN0aWNETlNEb21haW4iOiJodHRwczpcL1wvZG5zLmdvb2dsZVwvZG5zLXF1ZXJ5IiwiUmVtb3RlRE5TRG9tYWluIjoiaHR0cHM6XC9cL2Nsb3VkZmxhcmUtZG5zLmNvbVwvZG5zLXF1ZXJ5IiwiRG9tZXN0aWNETlNJcCI6IjguOC44LjgiLCJEaXJlY3RTaXRlcyI6WyJnZW9zaXRlOmNhdGVnb3J5LWlyIiwiZ2Vvc2l0ZTpjYXRlZ29yeS1iYW5rLWlyIiwiZ2Vvc2l0ZTpjYXRlZ29yeS1ib3Vyc2UtaXIiLCJnZW9zaXRlOmNhdGVnb3J5LWVkdWNhdGlvbi1pciIsImdlb3NpdGU6Y2F0ZWdvcnktZm9ydW1zLWlyIiwiZ2Vvc2l0ZTpjYXRlZ29yeS1nb3YtaXIiLCJnZW9zaXRlOmNhdGVnb3J5LWluc3VyYW5jZS1pciIsImdlb3NpdGU6Y2F0ZWdvcnktbWVkaWEtaXIiLCJnZW9zaXRlOmNhdGVnb3J5LW5ld3MtaXIiLCJnZW9zaXRlOmNhdGVnb3J5LXBheW1lbnQtaXIiLCJnZW9zaXRlOmNhdGVnb3J5LXNjaG9sYXItaXIiLCJnZW9zaXRlOmNhdGVnb3J5LXNob3BwaW5nLWlyIiwiZ2Vvc2l0ZTpjYXRlZ29yeS1zb2NpYWwtbWVkaWEtaXIiLCJnZW9zaXRlOmNhdGVnb3J5LXRlY2gtaXIiLCJnZW9zaXRlOmNhdGVnb3J5LXRyYXZlbC1pciIsImdlb3NpdGU6cHJpdmF0ZSJdLCJSZW1vdGVETlNJcCI6IjEuMS4xLjEiLCJVc2VDaHVua0ZpbGVzIjp0cnVlLCJHZW9zaXRlVXJsIjoiaHR0cHM6XC9cL2dpdGh1Yi5jb21cL0xveWFsc29sZGllclwvdjJyYXktcnVsZXMtZGF0XC9yZWxlYXNlc1wvbGF0ZXN0XC9kb3dubG9hZFwvZ2Vvc2l0ZS5kYXQiLCJCbG9ja1NpdGVzIjpbXSwiUHJveHlJcCI6W10sIkRvbWFpblN0cmF0ZWd5IjoiSVBJZk5vbk1hdGNoIiwiUHJveHlTaXRlcyI6WyJnZW9zaXRlOmdyZWF0ZmlyZSJdLCJEbnNIb3N0cyI6eyJjbG91ZGZsYXJlLWRucy5jb20iOiIxLjEuMS4xIiwiZG5zLmdvb2dsZSI6IjguOC44LjgifSwiTmFtZSI6IvCfh67wn4e3IElSQU4gUm91dGluZyBSdWxlc2V0IiwiR2VvaXBVcmwiOiJodHRwczpcL1wvZ2l0aHViLmNvbVwvTG95YWxzb2xkaWVyXC92MnJheS1ydWxlcy1kYXRcL3JlbGVhc2VzXC9sYXRlc3RcL2Rvd25sb2FkXC9nZW9pcC5kYXQiLCJCbG9ja0lwIjpbXSwiR2xvYmFsUHJveHkiOnRydWUsIkRvbWVzdGljRE5TVHlwZSI6IkRvSCJ9#🇮🇷 IRAN Routing Ruleset';
