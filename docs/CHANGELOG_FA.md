# تغییرات SHIN VPN 1.2.0

## رفع باگ‌ها

1. **بیلد خراب بود:** `pubspec.yaml` به `assets/routing/` اشاره می‌کرد ولی پوشه وجود نداشت؛ `flutter pub get`/`build` شکست می‌خورد. فایل‌های قوانین ایران و روسیه اضافه شدند.
2. **هک سنگین مقیاس UI:** کل صفحه با `OverflowBox + Transform.scale(0.68~0.88)` رندر و سپس کوچک می‌شد — مصرف رستر بالا و متن غیر شارپ. جایگزین: `MediaQuery.textScaler`.
3. **ذخیره‌سازی روی UI thread:** با هر تغییر کوچک (حتی انتخاب سرور) تمام سرورها با JSON Encode کامل ذخیره می‌شدند. الان انکود در `compute()` (Isolate) با debounce ۷۰۰ms انجام می‌شود.
4. **لیست سرورها بدون lazy build:** همهٔ ردیف‌ها با `Column` ساخته می‌شدند؛ با ۵۰۰ سرور جَنک جدی بود. الان یک `ListView.builder` تخت است.
5. **Auto-Failover خلاف مستندات:** کد قبلی سرور را خودکار عوض می‌کرد؛ مستند می‌گفت فقط پیشنهاد. الان واقعاً فقط پیشنهاد می‌دهد.
6. **Reconnect بی‌صدا شکست می‌خورد:** اگر `pendingTarget` فعال بود، `toggleVpn` رد می‌شد و تغییر سرور هنگام اتصال هیچ نمی‌کرد.
7. **تنظیمات بی‌اثر:** «Best of Two» و «اعمال مسیریابی روی پینگ» ذخیره می‌شدند اما در موتور پینگ استفاده نمی‌شدند؛ وصل شدند. «MTU» هیچ‌جا اعمال نمی‌شد؛ حذف شد.
8. **مرتب‌سازی ناپایدار:** comparator با `if (!sort) return 0` گاهی ترتیب ناپایدار می‌ساخت؛ مرتب‌سازی پایدار با tie-break ایندکس جایگزین شد.
9. **CIDR نامعتبر:** پیشوندهای `/33..99` برای IPv4 پذیرفته می‌شدند؛ الان رد می‌شوند.
10. **نسخهٔ هستهٔ Xray هاردکد بود؛ الان از API واقعی پلاگین خوانده می‌شود.**
11. **مقایسهٔ نسخه ۳ بار تکرار شده بود** (`isNewerVersion` و دو کپی داخلی)؛ یکی شد.
12. **قفل آپدیت اشتراک busy-wait بود**؛ الان زنجیرهٔ Future تمیز است.

## ساختار

- `main_shell.dart` با ۵۳۰۳ خط به ماژول‌های زیر تبدیل شد:

```text
lib/core/       ثابت‌ها، فرمت‌کننده‌ها، کشورها
lib/models/     ServerItem، SubscriptionItem
lib/parsing/    لینک‌ها، روتینگ، import اشتراک
lib/data/       AppStorage (فایل + prefs + مهاجرت)
lib/services/   VpnEngine، PingEngine، ConfigBuilder، UpdateService، BackgroundActions
lib/controller/ AppController + ۵ پارت عملیاتی
lib/ui/         home/ (لیست تخت lazy)، settings/، onboarding
```

- پکیج Kotlin: `com.example.happ_vpn` → `io.shainvpn.client` (هم‌تراز با applicationId).
- کانال MethodChannel و اکشن‌های برادکست به namespace جدید مهاجرت کردند.
- ویجت: layout واقعی با `widget_status_text`/`widget_server_text`/`widget_action_button` و حذف `getIdentifier`های بی‌اثر.

## پرفورمنس

- انکود و نوشتن داده‌ها: Isolate + debounce + نوشتن اتمیک (tmp→rename).
- لیست اصلی: `ListView.builder` تخت — فقط ردیف‌های قابل نمایش ساخته می‌شوند.
- انتظار اتصال هستهٔ پینگ: جای تأخیر ثابت ۸۰۰ms، polling وضعیت تا ۲.۵s.
- `gradle.properties`: از `-Xmx8G/4G` به `-Xmx4G/1G` (اجرای CI سبک‌تر).
- CI: `flutter pub cache clean` حذف و کش Flutter فعال شد؛ گام analyze+test قبل از بیلد اضافه شد.

## تست‌ها

- ۴۳ تست واحد جدید: پارسر لینک‌ها (vless/vmess/trojan/ss)، Base64 loose، روتینگ (happ/CIDR/JSON)، import اشتراک، سازندهٔ کانفیگ، فرمت‌کننده‌ها و کشورها.
- `flutter analyze` کاملاً بدون هشدار.
