# گزارش فنی و بررسی SHIN VPN 1.2.0

## خلاصهٔ بازنویسی

نسخهٔ ۱٫۲٫۰ بازنویسی کامل کد نسخهٔ ۱٫۱٫۰ است: همان رفتار کاربری، با معماری تمیزتر، باگ‌های رفع‌شده و پرفورمنس بالاتر. حجم کد Dart از حدود ۸٬۱۰۰ خط در ۷ فایل (با یک فایل ۵٬۳۰۰ خطی) به ماژول‌های کوچکِ لایه‌بندی‌شده با importهای مستقل تبدیل شد.

## معماری جدید

| لایه | مسیر | مسئولیت |
|---|---|---|
| core | `lib/core/` | ثابت‌ها، کانال MethodChannel، فرمت‌کننده‌ها، تشخیص کشور |
| models | `lib/models/` | `ServerItem`، `SubscriptionItem`، `extractServerEndpoint` |
| parsing | `lib/parsing/` | پارسر لینک‌های vless/vmess/trojan/ss/socks، روتینگ happ/CIDR، import اشتراک |
| data | `lib/data/` | `AppStorage`: فایل JSON سرورها (atomie write + Isolate encode + debounce) + مهاجرت از SharedPreferences |
| services | `lib/services/` | `VpnEngine` (پوشش پلاگین)، `PingEngine` (هستهٔ موقت چند-inbound)، `ConfigBuilder`، آپدیت برنامه، اکشن‌های پس‌زمینه |
| controller | `lib/controller/` | `AppController` (ChangeNotifier) + پارت‌های عملیاتی: اشتراک، پینگ، آپدیت، پشتیبان، اپ‌ها |
| ui | `lib/ui/` | صفحهٔ اصلی با لیست تخت lazy، شیت‌ها، تنظیمات، onboarding |

State: یک `AppController` مرکزی؛ UI با `ListenableBuilder` گوش می‌دهد. وضعیت سرعت/مدت اتصال جداگانه با `ValueNotifier` منتشر می‌شود تا rebuild کل صفحه رخ ندهد.

## باگ‌های رفع‌شده (مهم‌ترین‌ها)

1. **asset گمشده:** `pubspec.yaml` به `assets/routing/` اشاره می‌کرد؛ پوشه وجود نداشت و بیلد شکست می‌خورد → دو فایل قوانین اضافه شد.
2. **مقیاس UI با Transform.scale:** رستر دوبارهٔ کل صفحه و متن غیر شارپ → `TextScaler`.
3. **ذخیرهٔ سنگین روی UI thread:** سریالایز کامل سرورها در هر تعامل → Isolate + debounce + نوشتن اتمیک tmp→rename (همراه با .bak).
4. **لیست بدون lazy:** Column تو در تو برای همهٔ سرورها → `ListView.builder` تخت.
5. **Failover بدون اجازه:** تعویض خودکار سرور علی‌رغم مستندات → فقط پیشنهاد (پیام + Toast).
6. **reconnect بی‌صدا:** قفل pending مانع reconnect بعد از تغییر سرور می‌شد → پاک شدن pending قبل از toggle.
7. **تنظیمات بی‌اثر:** Best-of-Two، اعمال روتینگ روی پینگ → به `PingSettings` وصل شد؛ MTU بی‌استفاده → حذف.
8. **مرتب‌سازی ناپایدار:** comparator با return 0 وسط کار → مرتب‌سازی پایدار با tie-break.
9. **CIDR IPv4 نامعتبر (/>32):** پذیرفته می‌شد → رد می‌شود.
10. **نسخهٔ هستهٔ Xray هاردکد → API واقعی `getCoreVersion()`.**
11. **تکرار کد:** سه پیاده‌سازی مقایسهٔ نسخه، دو پیاده‌سازی fetch release → یکی شدند.
12. **mutex اشتراک با busy-wait** → زنجیرهٔ Future.

## موارد حفظ‌شده

- همهٔ پروتکل‌های ورودی (VLESS/VMess/Trojan/Shadowsocks/SOCKS)، اشتراک با fallback و UA rotation
- Split Tunneling + انتخاب خودکار اپ‌های ایرانی
- ویجت، Quick Settings Tile، Boot Receiver، قطع از اعلان (patch CI پلاگین)
- قوانین روتینگ ایران پیش‌فرض، AdBlock، Fragment، Mux، DNS
- تایمر خواب، علاقه‌مندی‌ها، گروه‌بندی کشور، صندوق پیام، تست IP واقعی
- بروزرسانی خودکار اشتراک با بازهٔ مستقل، هشدار ۸۰٪ حجم
- بروزرسانی برنامه از GitHub Releases با دانلود و نصب داخل برنامه
- فونت Vazirmatn، تم روشن/تاریک، اندازهٔ رابط، onboarding

## محدودیت‌های اعتبارسنجی این تحویل

- `flutter analyze` (صفر یافته) و `flutter test` (۴۳/۴۳ سبز) روی همین مخزن اجرا و تأیید شدند.
- **بیلد کامل Android نیز به‌صورت محلی انجام و تأیید شد:** `flutter build apk --debug --target-platform android-arm64` با موفقیت `app-debug.apk` (۱۰۶٫۸MB) ساخت — یعنی کامپایل Dart، کاتلینِ پکیج جدید `io.shainvpn.client`، منابع (ویجت/assetها) و Manifest همگی سالم‌اند. (بیلد محلی با میرورهای pub/Maven انجام شد؛ در بسته نهایی هیچ میروری در فایل‌های Gradle باقی نمانده است.)
- تست روی دستگاه واقعی (اتصال واقعی، ویجت، QS Tile، boot) قبل از انتشار لازم است.

## سناریوهای دستی ضروری قبل از انتشار

- اتصال/قطع از صفحهٔ اصلی، Quick Settings، ویجت و اعلان
- تست پینگ با ۱، ۵۰ و ۲۰۰ سرور؛ تست پینگ هنگام اتصال
- تغییر سرور هنگام اتصال (reconnect)
- وارد کردن کانفیگ و اشتراک با TLS معتبر و نامعتبر
- مهاجرت از نسخهٔ ۱٫۱٫۰ (سرورها و اشتراک‌های قبلی باید حفظ شوند)
