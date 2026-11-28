// تشخیص کشور از نام سرور و ساخت پرچم برای نمایش.

const Map<String, String> kCountryNames = {
  'DE': 'آلمان', 'US': 'آمریکا', 'GB': 'انگلیس', 'FI': 'فنلاند',
  'NL': 'هلند', 'TR': 'ترکیه', 'FR': 'فرانسه', 'CA': 'کانادا',
  'JP': 'ژاپن', 'SG': 'سنگاپور', 'AE': 'امارات', 'IR': 'ایران',
  'RU': 'روسیه', 'SE': 'سوئد', 'CH': 'سوئیس', 'HK': 'هنگ‌کنگ',
  'AU': 'استرالیا', 'NO': 'نروژ', 'IT': 'ایتالیا', 'ES': 'اسپانیا',
  'KR': 'کره جنوبی', 'IN': 'هند', 'AT': 'اتریش', 'PL': 'لهستان',
  'CZ': 'چک', 'RO': 'رومانی', 'UA': 'اوکراین', 'BG': 'بلغارستان',
  'MD': 'مولداوی', 'AL': 'آلبانی', 'BR': 'برزیل', 'ID': 'اندونزی',
};

const Map<String, List<String>> kCountryKeywords = {
  'DE': ['germany', 'german', 'آلمان', 'frankfurt', 'berlin'],
  'US': ['usa', 'united states', 'america', 'آمریکا', 'new york', 'los angeles'],
  'GB': ['united kingdom', 'england', 'london', 'انگلیس', 'بریتانیا'],
  'FI': ['finland', 'فنلاند', 'helsinki'],
  'NL': ['netherlands', 'holland', 'هلند', 'amsterdam'],
  'TR': ['turkey', 'turkiye', 'ترکیه', 'istanbul'],
  'FR': ['france', 'فرانسه', 'paris'],
  'CA': ['canada', 'کانادا'],
  'JP': ['japan', 'ژاپن', 'tokyo'],
  'SG': ['singapore', 'سنگاپور'],
  'AE': ['uae', 'emirates', 'امارات', 'dubai'],
  'IR': ['iran', 'ایران', 'tehran', 'تهران'],
  'RU': ['russia', 'روسیه', 'moscow'],
  'SE': ['sweden', 'سوئد'],
  'CH': ['switzerland', 'سوئیس'],
  'HK': ['hong kong', 'هنگ'],
  'AU': ['australia', 'استرالیا'],
  'NO': ['norway', 'نروژ'],
  'IT': ['italy', 'ایتالیا'],
  'ES': ['spain', 'اسپانیا'],
  'KR': ['korea', 'کره'],
  'IN': ['india', 'هند'],
  'AT': ['austria', 'اتریش'],
  'PL': ['poland', 'لهستان'],
  'UA': ['ukraine', 'اوکراین'],
};

/// اول پرچم‌های ایموجی کشور بررسی می‌شوند، بعد کلیدواژه‌های متنی.
String detectCountryFromText(String text) {
  final runes = text.runes.toList();
  for (var i = 0; i + 1 < runes.length; i++) {
    final a = runes[i];
    final b = runes[i + 1];
    if (a >= 0x1F1E6 && a <= 0x1F1FF && b >= 0x1F1E6 && b <= 0x1F1FF) {
      return String.fromCharCodes([a - 0x1F1E6 + 0x41, b - 0x1F1E6 + 0x41]);
    }
  }
  final lower = text.toLowerCase();
  for (final entry in kCountryKeywords.entries) {
    for (final kw in entry.value) {
      if (lower.contains(kw)) return entry.key;
    }
  }
  return '';
}

/// کد دوحرفی کشور → ایموجی پرچم.
String flagOf(String code) {
  if (code.length != 2) return '🌐';
  final c = code.toUpperCase();
  return String.fromCharCodes([
    0x1F1E6 + c.codeUnitAt(0) - 0x41,
    0x1F1E6 + c.codeUnitAt(1) - 0x41,
  ]);
}
