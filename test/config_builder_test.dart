import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shin_vpn/services/config_builder.dart';

ConfigOptions _opts() => const ConfigOptions(
      selectedDns: '1.1.1.1',
      bypassLan: true,
      bypassIran: true,
      enableMux: false,
      allowInsecure: false,
      enableAdBlock: false,
      enableIPv6: false,
      enableTlsFragment: false,
      fragmentPackets: 'tlshello',
      fragmentLength: '10-20',
      fragmentInterval: '10-20',
      customDirectIps: [],
      customDirectDomains: [],
      presetRules: [],
    );

final String rawConfig = jsonEncode({
  'log': {'loglevel': 'none'},
  'inbounds': [],
  'outbounds': [
    {
      'tag': 'proxy',
      'protocol': 'vless',
      'settings': {
        'vnext': [
          {'address': 'example.com', 'port': 443, 'users': []}
        ]
      },
      'streamSettings': {'network': 'tcp'}
    }
  ]
});

void main() {
  test('buildCustomizedConfig adds dns, routing and helper outbounds', () {
    final out = buildCustomizedConfig(rawConfig, _opts());
    final cfg = jsonDecode(out) as Map<String, dynamic>;

    expect(cfg['dns'], isNotNull);
    final routing = cfg['routing'];
    final rules = routing['rules'] as List;

    // قوانین پایه: DNS + مسدودسازی QUIC + LAN + بای‌پس ایران + fallback proxy
    expect(rules.length, greaterThanOrEqualTo(5));
    expect(
      cfg['outbounds'].any((o) => o['tag'] == 'direct'),
      isTrue,
    );
    expect(
      cfg['outbounds'].any((o) => o['tag'] == 'blackhole'),
      isTrue,
    );
    // fallback نهایی به outbound اصلی
    final lastRule = rules.last;
    expect(lastRule['outboundTag'], 'proxy');
  });

  test('bypassIran rules include .ir domains and Iran IP ranges', () {
    final out = buildCustomizedConfig(rawConfig, _opts());
    final rules =
        (jsonDecode(out)['routing']['rules'] as List).cast<Map>();
    final domainRule = rules.firstWhere(
        (r) => (r['domain'] as List?)?.contains('regexp:.*\\.ir\$') == true);
    expect(domainRule['outboundTag'], 'direct');
    final ipRule = rules.firstWhere((r) =>
        (r['ip'] as List?)?.contains('2.144.0.0/14') == true);
    expect(ipRule['outboundTag'], 'direct');
  });

  test('fragment outbound is appended when enabled', () {
    const opts = ConfigOptions(
      selectedDns: '1.1.1.1',
      bypassLan: true,
      bypassIran: false,
      enableMux: false,
      allowInsecure: false,
      enableAdBlock: false,
      enableIPv6: false,
      enableTlsFragment: true,
      fragmentPackets: 'tlshello',
      fragmentLength: '10-20',
      fragmentInterval: '10-20',
      customDirectIps: [],
      customDirectDomains: [],
      presetRules: [],
    );
    final out = buildCustomizedConfig(rawConfig, opts);
    final cfg = jsonDecode(out) as Map<String, dynamic>;
    expect(cfg['outbounds'].any((o) => o['tag'] == 'fragment'), isTrue);
    final main = (cfg['outbounds'] as List)[0];
    expect(main['streamSettings']['sockopt']['dialerProxy'], 'fragment');
  });

  test('buildLightweightPingConfig strips routing and sniffing', () {
    final full = buildCustomizedConfig(rawConfig, _opts());
    final light = jsonDecode(
        buildLightweightPingConfig(full, allowInsecure: false));
    expect(light['routing'], isNull);
    expect(light['dns'], isNull);
    for (final inb in light['inbounds']) {
      expect(inb.containsKey('sniffing'), isFalse);
    }
  });

  test('invalid json passes through unchanged', () {
    expect(buildCustomizedConfig('oops', _opts()), 'oops');
  });
}
