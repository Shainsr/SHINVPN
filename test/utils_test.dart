import 'package:flutter_test/flutter_test.dart';
import 'package:shin_vpn/core/countries.dart';
import 'package:shin_vpn/core/formatters.dart';

void main() {
  group('isNewerVersion', () {
    test('compares semantically', () {
      expect(isNewerVersion('1.2.1', '1.2.0'), isTrue);
      expect(isNewerVersion('1.10.0', '1.9.9'), isTrue);
      expect(isNewerVersion('1.2.0', '1.2.0'), isFalse);
      expect(isNewerVersion('1.1.9', '1.2.0'), isFalse);
    });

    test('ignores v prefix and non numeric chars', () {
      expect(isNewerVersion('v2.0.0', '1.9.9'), isTrue);
    });
  });

  group('fmtBytes', () {
    test('formats sizes', () {
      expect(fmtBytes(500), '500 B');
      expect(fmtBytes(2048), '2.0 KB');
      expect(fmtBytes(5 * 1024 * 1024), '5.00 MB');
      expect(fmtBytes(3 * 1024 * 1024 * 1024), '3.00 GB');
    });

    test('speed suffix', () {
      expect(fmtBytes(10, isSpeed: true), '10 B/s');
    });
  });

  group('fmtAgo', () {
    test('zero means never', () {
      expect(fmtAgo(0), 'هرگز');
    });
    test('minutes/hours/days', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      expect(fmtAgo(now - 2 * 60 * 1000), contains('دقیقه'));
      expect(fmtAgo(now - 3 * 3600 * 1000), contains('ساعت'));
      expect(fmtAgo(now - 2 * 86400 * 1000), contains('روز'));
    });
  });

  group('detectCountryFromText', () {
    test('detects flag emoji', () {
      expect(detectCountryFromText('🇩🇪 Frankfurt 1'), 'DE');
    });
    test('detects keywords', () {
      expect(detectCountryFromText('London-02'), 'GB');
      expect(detectCountryFromText('تهران'), 'IR');
    });
    test('unknown stays empty', () {
      expect(detectCountryFromText('srv-99'), '');
    });
  });

  group('flagOf', () {
    test('converts code to emoji', () {
      expect(flagOf('DE'), '🇩🇪');
    });
    test('fallback for unknown', () {
      expect(flagOf('xyz'), '🌐');
    });
  });
}
