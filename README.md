# SHIN VPN (نسخهٔ ۱٫۲٫۰ — بازنویسی کامل)

کلاینت VPN اندروید با Flutter و هستهٔ Xray. این نسخه بازنویسی کاملِ ساختار، رفع باگ و بهینه‌سازی پرفورمنس نسخهٔ ۱٫۱٫۰ است.

## پیش‌نیازها

- Flutter stable نسخهٔ `3.29.3` (همان نسخهٔ CI)
- JDK 17
- Android SDK با Build Tools سازگار

## دریافت وابستگی‌ها و اجرا

```bash
flutter pub get
flutter run
```

## تست و بررسی ایستا

```bash
flutter analyze   # بدون هیچ هشداری
flutter test      # ۴۳ تست واحد برای منطق هسته
```

## ساخت APK

```bash
flutter build apk --release --split-per-abi
```

برای ساخت Release محلی، فایل `android/key.properties` و keystore معتبر لازم است. این فایل‌ها نباید وارد Git شوند.

### ساخت کلید امضای انتشار

```bash
keytool -genkey -v -keystore shin-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias shin
```

مقادیر `key.properties` باید شامل `storePassword`، `keyPassword`، `keyAlias` و `storeFile` باشند. از keystore نسخهٔ پشتیبان امن نگه دارید؛ تغییر کلید امضا مانع نصب آپدیت روی نسخهٔ قبلی می‌شود.

## GitHub Actions و انتشار

Workflow در `.github/workflows/android.yml` اجرا می‌شود:

- **گام جدید:** روی هر push/PR ابتدا `flutter analyze` و `flutter test` اجرا می‌شوند؛ بیلد فقط اگر هر دو سبز باشند.
- روی branch و Pull Request از کلید موقت CI استفاده می‌کند.
- روی tag با الگوی `v*` فقط از کلید انتشار ذخیره‌شده در GitHub Secrets استفاده می‌کند.
- برای انتشار tag، این Secrets لازم‌اند: `KEYSTORE_BASE64`، `KEYSTORE_PASSWORD`، `KEY_ALIAS` و `KEY_PASSWORD`.
- APKهای `armeabi-v7a` و `arm64-v8a` ساخته می‌شوند.

برای انتشار نسخهٔ جدید:

1. مقدار `version` در `pubspec.yaml` و مقدار پیش‌فرض `kAppVersion` در `lib/core/constants.dart` را هماهنگ کنید.
2. شمارهٔ build بعد از `+` در `pubspec.yaml` را افزایش دهید.
3. تغییرات را push کنید و tag بسازید:

```bash
git tag v1.2.0
git push origin v1.2.0
```

## ساختار پروژه

```text
.
├── .github/workflows/       # CI: analyze + test + بیلد و انتشار APK
├── android/
│   └── app/src/main/kotlin/io/shainvpn/client/  # کد Native (ویجت، Quick Settings، Boot)
├── assets/
│   ├── fonts/               # فونت‌های Vazirmatn
│   └── routing/             # قوانین روتینگ آماده (ایران/روسیه)
├── docs/                    # مستندات و گزارش بررسی پروژه
├── lib/
│   ├── main.dart            # نقطهٔ ورود
│   ├── app.dart             # ریشهٔ MaterialApp، تم و مقیاس متن
│   ├── core/                # ثابت‌ها، فرمت‌کننده‌ها، کشورها
│   ├── models/              # ServerItem و SubscriptionItem
│   ├── parsing/             # پارسر لینک‌ها، روتینگ و اشتراک‌ها
│   ├── data/                # ذخیره‌سازی (فایل JSON + SharedPreferences)
│   ├── services/            # موتور VPN، پینگ، بروزرسانی، اکشن‌های پس‌زمینه
│   ├── controller/          # AppController + پارت‌های عملیاتی (اشتراک/پینگ/آپدیت/پشتیبان/اپ‌ها)
│   └── ui/
│       ├── home/            # صفحهٔ اصلی (لیست lazy)، شیت‌ها و ویجت‌ها
│       ├── settings/        # تنظیمات، فوق پیشرفته، Split Tunneling
│       ├── onboarding.dart
│       └── theme.dart
├── test/                    # تست‌های واحد منطق هسته
└── pubspec.yaml
```

## تغییرات مهم نسبت به ۱٫۱٫۰

- ساختار فایل‌ها: تک‌فایل ۵۳۰۰ خطی `main_shell.dart` به ماژول‌های کوچک با لایه‌بندی مشخص تبدیل شد؛ `part`های قدیمی حذف و هر فایل import مستقل دارد.
- پرفورمنس UI: لیست سرورها از `Column` تو در توی بدون laziness به یک `ListView.builder` تخت تبدیل شد؛ حتی با ۵۰۰+ سرور فقط ردیف‌های قابل نمایش ساخته می‌شوند.
- پرفورمنس ذخیره‌سازی: انکود JSON سرورها به Isolate منتقل و با debounce نوشته می‌شود؛ دیگر هر تغییر UI باعث سریالایز کامل لیست سرورها نیست.
- رفع باگ بیلد: `pubspec.yaml` به پوشهٔ `assets/routing/` اشاره می‌کرد که وجود نداشت و `flutter build` را می‌شکست؛ فایل‌ها اضافه شدند.
- رفع باگ UI: هک `Transform.scale(0.78)` برای «اندازهٔ رابط» حذف شد و با `TextScaler` استاندارد جایگزین شد (متن شارپ، رندر سبک‌تر).
- رفع باگ تنظیمات: چند تنظیم که ذخیره می‌شدند اما اثری نداشتند (Best-of-Two، اعمال مسیریابی روی پینگ) واقعاً به موتور پینگ وصل شدند؛ تنظیم بی‌اثر MTU حذف شد.
- رفع باگ Failover: پایش سلامت دیگر بدون اجازه سرور عوض نمی‌کند؛ فقط پیشنهاد می‌دهد (مطابق مستندات قبلی).
- رفع باگ Reconnect: تغییر سرور هنگام اتصال قبلاً گاهی بی‌صدا شکست می‌خورد (قفل pending)؛ اصلاح شد.
- رفع باگ پارسر: پیشوندهای CIDR نامعتبر IPv4 (مثل `/99`) پذیرفته نمی‌شوند.
- نام پکیج Kotlin از `com.example.happ_vpn` به `io.shainvpn.client` (همان applicationId) تغییر کرد؛ کانال MethodChannel و اکشن‌های برادکست هم‌اهنگ تغییر کردند.
- ویجت صفحهٔ اصلی بازنویسی شد: حالا وضعیت، نام سرور و دکمهٔ اتصال/قطع واقعی دارد.
- نسخهٔ هستهٔ Xray از API واقعی پلاگین خوانده می‌شود (قبلاً هاردکد بود).
- تست واحد: ۴۳ تست برای پارسرها، سازندهٔ کانفیگ، فرمت‌کننده‌ها و تشخیص کشور.
