import 'dart:convert';
import 'dart:io';

import '../core/constants.dart';
import '../core/routing_presets.dart';
import '../parsing/link_parser.dart';
import '../models/server_item.dart';

/// مجموعهٔ تنظیمات اثرگذار روی ساخت کانفیگ نهایی.
class ConfigOptions {
  final String selectedDns;
  final bool bypassLan;
  final bool bypassIran;
  final bool enableMux;
  final bool allowInsecure;
  final bool enableAdBlock;
  final bool enableIPv6;
  final bool enableTlsFragment;
  final String fragmentPackets;
  final String fragmentLength;
  final String fragmentInterval;
  final List<String> customDirectIps;
  final List<String> customDirectDomains;
  final Set<String> enabledPresets;

  const ConfigOptions({
    required this.selectedDns,
    required this.bypassLan,
    required this.bypassIran,
    required this.enableMux,
    required this.allowInsecure,
    required this.enableAdBlock,
    required this.enableIPv6,
    required this.enableTlsFragment,
    required this.fragmentPackets,
    required this.fragmentLength,
    required this.fragmentInterval,
    required this.customDirectIps,
    required this.customDirectDomains,
    this.enabledPresets = const <String>{},
  });
}

/// ساخت کانفیگ نهایی اجرا: DNS، Routing، Mux، Fragment و قوانین بای‌پس.
String buildCustomizedConfig(String rawJson, ConfigOptions o) {
  try {
    final JsonMap config = JsonMap.from(jsonDecode(rawJson));
    final serverEp = extractServerEndpoint(rawJson);
    final isServerDomain =
        serverEp != null && InternetAddress.tryParse(serverEp.host) == null;
    final effectiveDns = o.enableAdBlock ? '94.140.14.14' : o.selectedDns;

    config['dns'] = {
      'servers': <dynamic>[
        if (isServerDomain)
          {
            'address': 'localhost',
            'domains': ['full:${serverEp.host}'],
          },
        effectiveDns,
        if (effectiveDns != '1.1.1.1') '1.1.1.1',
        if (effectiveDns != '8.8.8.8') '8.8.8.8',
        if (o.bypassIran)
          {
            'address': '217.218.127.127',
            'port': 53,
            'domains': ['regexp:.*\\.ir\$'],
          },
      ],
      'queryStrategy': o.enableIPv6 ? 'UseIP' : 'UseIPv4',
    };

    if (config['inbounds'] is! List || (config['inbounds'] as List).isEmpty) {
      config['inbounds'] = LinkParser.standardInbounds();
    } else {
      final List inbounds = config['inbounds'];
      bool hasHttp = false;
      for (final inb in inbounds) {
        if (inb is Map) {
          if (inb['protocol'] == 'socks') {
            inb['port'] ??= 10808;
            inb['listen'] ??= '127.0.0.1';
            if (inb['settings'] is Map) {
              inb['settings']['udp'] = true;
              inb['settings']['auth'] ??= 'noauth';
            } else {
              inb['settings'] = {'auth': 'noauth', 'udp': true, 'userLevel': 8};
            }
          }
          if (inb['protocol'] == 'http') {
            hasHttp = true;
          }
          inb['sniffing'] = {
            'enabled': true,
            'destOverride': ['http', 'tls', 'quic'],
            'routeOnly': false,
          };
        }
      }
      if (!hasHttp) {
        inbounds.add({
          'tag': 'http',
          'port': 10809,
          'protocol': 'http',
          'listen': '127.0.0.1',
          'settings': {'userLevel': 8},
          'sniffing': {
            'enabled': true,
            'destOverride': ['http', 'tls', 'quic'],
            'routeOnly': false,
          },
        });
      }
    }

    String mainProxyTag = 'proxy';
    if (config['outbounds'] is List &&
        (config['outbounds'] as List).isNotEmpty) {
      final List outbounds = config['outbounds'];
      if (outbounds[0] is Map) {
        final mainOut = outbounds[0] as Map;
        mainOut['tag'] ??= 'proxy';
        mainProxyTag = mainOut['tag'].toString();

        final proto = (mainOut['protocol'] ?? '').toString().toLowerCase();
        final muxable =
            proto == 'vless' || proto == 'vmess' || proto == 'trojan';
        if (muxable) {
          mainOut['mux'] = {
            'enabled': o.enableMux,
            'concurrency': o.enableMux ? 8 : -1,
          };
        }
        if (o.allowInsecure &&
            mainOut['streamSettings'] is Map &&
            (mainOut['streamSettings'] as Map)['tlsSettings'] is Map) {
          (mainOut['streamSettings'] as Map)['tlsSettings']['allowInsecure'] =
              true;
        }

        if (o.enableTlsFragment &&
            (proto == 'vless' || proto == 'vmess' || proto == 'trojan')) {
          mainOut['streamSettings'] ??= <String, dynamic>{};
          if (mainOut['streamSettings'] is Map) {
            final streamMap = mainOut['streamSettings'] as Map;
            streamMap['sockopt'] ??= <String, dynamic>{};
            if (streamMap['sockopt'] is Map) {
              (streamMap['sockopt'] as Map)['dialerProxy'] = 'fragment';
            }
          }
          outbounds.removeWhere((ob) => ob is Map && ob['tag'] == 'fragment');
          outbounds.add({
            'tag': 'fragment',
            'protocol': 'freedom',
            'settings': {
              'fragment': {
                'packets': o.fragmentPackets,
                'length': o.fragmentLength,
                'interval': o.fragmentInterval,
              },
            },
            'streamSettings': {
              'sockopt': {'tcpNoDelay': true},
            },
          });
        }
      }
      if (!outbounds.any((ob) => ob is Map && ob['tag'] == 'direct')) {
        outbounds.add({
          'tag': 'direct',
          'protocol': 'freedom',
          'settings': {'domainStrategy': 'UseIP'}
        });
      }
      if (!outbounds.any((ob) => ob is Map && ob['tag'] == 'blackhole')) {
        outbounds.add({
          'tag': 'blackhole',
          'protocol': 'blackhole',
          'settings': {}
        });
      }
      if (!outbounds.any((ob) => ob is Map && ob['tag'] == 'dns-out')) {
        outbounds.add({'tag': 'dns-out', 'protocol': 'dns'});
      }
    }

    final List<dynamic> rules = [
      {
        'type': 'field',
        'inboundTag': ['socks', 'http'],
        'port': '53',
        'outboundTag': 'dns-out',
      },
      {
        'type': 'field',
        'network': 'udp',
        'port': '443',
        'outboundTag': 'blackhole',
      },
    ];

    if (o.enableAdBlock) {
      rules.add({
        'type': 'field',
        'domain': [
          'domain:doubleclick.net',
          'domain:googlesyndication.com',
          'domain:googleadservices.com',
          'domain:adservice.google.com',
          'domain:analytics.google.com',
          'domain:app-measurement.com',
          'domain:appsflyer.com',
          'domain:adjust.com',
          'domain:applovin.com',
          'domain:unityads.unity3d.com',
          'domain:adcolony.com',
          'domain:vungle.com',
          'domain:inmobi.com',
          'domain:mopub.com',
          'domain:criteo.com',
          'domain:taboola.com',
          'domain:outbrain.com',
          'keyword:adserver',
          'keyword:doubleclick',
        ],
        'outboundTag': 'blackhole',
      });
    }

    if (o.bypassLan) {
      rules.add({
        'type': 'field',
        'ip': [
          '10.0.0.0/8',
          '172.16.0.0/12',
          '192.168.0.0/16',
          '127.0.0.0/8'
        ],
        'outboundTag': 'direct'
      });
    }
    if (o.bypassIran) {
      final directDomains = <String>{
        'regexp:.*\\.ir\$',
        ...o.customDirectDomains,
      };
      rules.add({
        'type': 'field',
        'domain': directDomains.toList(),
        'outboundTag': 'direct'
      });

      final directIps = <String>{
        '217.218.127.127/32',
        '2.144.0.0/14',
        '5.52.0.0/16',
        '31.2.128.0/17',
        '37.98.0.0/16',
        '78.38.0.0/15',
        '79.127.0.0/16',
        ...o.customDirectIps,
      };
      rules.add({
        'type': 'field',
        'ip': directIps.toList(),
        'outboundTag': 'direct'
      });
    } else if (o.customDirectIps.isNotEmpty ||
        o.customDirectDomains.isNotEmpty) {
      final safeDomains = o.customDirectDomains.toList();
      if (safeDomains.isNotEmpty) {
        rules.add({
          'type': 'field',
          'domain': safeDomains,
          'outboundTag': 'direct'
        });
      }
      final safeIps = o.customDirectIps.toList();
      if (safeIps.isNotEmpty) {
        rules.add({
          'type': 'field',
          'ip': safeIps,
          'outboundTag': 'direct'
        });
      }
    }

    for (final preset in kRoutingPresets) {
      if (!o.enabledPresets.contains(preset.id)) continue;
      final rule = <String, dynamic>{'type': 'field'};
      if (preset.ips.isNotEmpty) rule['ip'] = preset.ips;
      if (preset.domains.isNotEmpty) rule['domain'] = preset.domains;
      if (preset.port != null) rule['port'] = preset.port;
      if (preset.network != null) rule['network'] = preset.network;
      rule['outboundTag'] = preset.outbound == 'proxy'
          ? mainProxyTag
          : (preset.outbound == 'block' ? 'blackhole' : 'direct');
      rules.add(rule);
    }

    rules.add({
      'type': 'field',
      'network': 'tcp,udp',
      'outboundTag': mainProxyTag,
    });

    config['routing'] = {
      'domainStrategy': 'IPIfNonMatch',
      'rules': rules,
    };

    return jsonEncode(config);
  } catch (_) {
    return rawJson;
  }
}

/// کانفیگ سبک برای تست پینگ: بدون routing/DNS/sniffing.
///
/// اگر [keepRouting] فعال باشد قوانین routing کاربر حفظ می‌شود
/// (تنظیم «اعمال مسیریابی روی پینگ»).
String buildLightweightPingConfig(
  String rawJson, {
  required bool allowInsecure,
  bool keepRouting = false,
}) {
  try {
    final JsonMap config = JsonMap.from(jsonDecode(rawJson));
    config['log'] = {'loglevel': 'none'};
    if (!keepRouting) {
      config.remove('routing');
      config.remove('dns');
    }
    if (config['inbounds'] is List) {
      for (final inb in config['inbounds']) {
        if (inb is Map) {
          inb.remove('sniffing');
        }
      }
    }
    if (allowInsecure &&
        config['outbounds'] is List &&
        (config['outbounds'] as List).isNotEmpty) {
      final first = config['outbounds'][0];
      if (first is Map &&
          first['streamSettings'] is Map &&
          (first['streamSettings'] as Map)['tlsSettings'] is Map) {
        (first['streamSettings'] as Map)['tlsSettings']['allowInsecure'] = true;
      }
    }
    return jsonEncode(config);
  } catch (_) {
    return rawJson;
  }
}
