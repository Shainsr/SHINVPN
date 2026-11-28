import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shin_vpn/models/server_item.dart';
import 'package:shin_vpn/parsing/link_parser.dart';

void main() {
  group('decodeBase64Loose', () {
    test('decodes standard base64', () {
      final enc = base64.encode(utf8.encode('hello world'));
      expect(LinkParser.decodeBase64Loose(enc), 'hello world');
    });

    test('decodes url-safe base64 without padding', () {
      final enc = base64Url.encode(utf8.encode('v2ray')).replaceAll('=', '');
      expect(LinkParser.decodeBase64Loose(enc), 'v2ray');
    });

    test('returns null for garbage', () {
      expect(LinkParser.decodeBase64Loose('!!!not-base64!!!'), isNull);
    });
  });

  group('parseHostPort', () {
    test('ipv4 with port', () {
      expect(LinkParser.parseHostPort('1.2.3.4:443')?.host, '1.2.3.4');
      expect(LinkParser.parseHostPort('1.2.3.4:443')?.port, 443);
    });

    test('ipv6 bracket form', () {
      final ep = LinkParser.parseHostPort('[2001:db8::1]:8443');
      expect(ep?.host, '2001:db8::1');
      expect(ep?.port, 8443);
    });

    test('invalid port returns null', () {
      expect(LinkParser.parseHostPort('host.com:99999'), isNull);
      expect(LinkParser.parseHostPort('host.com:abc'), isNull);
    });
  });

  group('splitLink', () {
    test('parses params and fragment', () {
      final p = LinkParser.splitLink(
          'vless://uuid-here@example.com:443?type=ws&path=%2Fws&security=tls#My%20Server');
      expect(p, isNotNull);
      expect(p!.scheme, 'vless');
      expect(p.userInfo, 'uuid-here');
      expect(p.host, 'example.com');
      expect(p.port, 443);
      expect(p.params['type'], 'ws');
      expect(p.params['path'], '/ws');
      expect(p.fragment, 'My Server');
    });
  });

  group('LinkParser.convert', () {
    test('vless + ws + tls', () {
      final c = LinkParser.convert(
          'vless://11111111-2222-3333-4444-555555555555@example.com:443?type=ws&path=/ws&host=cdn.example.com&security=tls&sni=example.com#TestVless');
      expect(c, isNotNull);
      expect(c!.protocol, 'VLESS');
      expect(c.remark, 'TestVless');
      final outbound = c.config['outbounds'][0];
      expect(outbound['protocol'], 'vless');
      expect(outbound['settings']['vnext'][0]['address'], 'example.com');
      expect(outbound['streamSettings']['network'], 'ws');
      expect(outbound['streamSettings']['security'], 'tls');
      // دربوندهای استاندارد socks/http موجودند
      final inbounds = c.config['inbounds'] as List;
      expect(inbounds.any((i) => i['protocol'] == 'socks'), isTrue);
      expect(inbounds.any((i) => i['protocol'] == 'http'), isTrue);
    });

    test('vmess base64 json link', () {
      final vmessJson = jsonEncode({
        'v': '2',
        'ps': 'TestVmess',
        'add': 'vm.example.com',
        'port': '443',
        'id': 'aaaabbbb-cccc-dddd-eeee-ffff00001111',
        'aid': '0',
        'scy': 'auto',
        'net': 'grpc',
        'type': 'gun',
        'host': '',
        'path': 'svc',
        'tls': 'tls',
        'sni': 'vm.example.com',
      });
      final c = LinkParser.convert(
          'vmess://${base64.encode(utf8.encode(vmessJson))}');
      expect(c, isNotNull);
      expect(c!.protocol, 'VMESS');
      expect(c.remark, 'TestVmess');
      final out = c.config['outbounds'][0];
      expect(out['streamSettings']['network'], 'grpc');
      expect(out['streamSettings']['grpcSettings']['serviceName'], 'svc');
      expect(out['streamSettings']['security'], 'tls');
    });

    test('trojan defaults to tls', () {
      final c = LinkParser.convert(
          'trojan://pass123@tj.example.com:443?sni=tj.example.com#TJ');
      expect(c, isNotNull);
      expect(c!.protocol, 'TROJAN');
      expect(c.config['outbounds'][0]['streamSettings']['security'], 'tls');
      expect(c.config['outbounds'][0]['settings']['servers'][0]['password'],
          'pass123');
    });

    test('shadowsocks plain userinfo', () {
      final c = LinkParser.convert(
          'ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@ss.example.com:8388#SS-Test');
      expect(c, isNotNull);
      expect(c!.protocol, 'SHADOWSOCKS');
      final server = c.config['outbounds'][0]['settings']['servers'][0];
      expect(server['method'], 'aes-256-gcm');
      expect(server['password'], 'password');
      expect(server['port'], 8388);
    });

    test('returns null for unknown scheme', () {
      expect(LinkParser.convert('unknown://foo'), isNull);
    });
  });

  group('extractServerEndpoint', () {
    test('finds first real outbound endpoint', () {
      final c = LinkParser.convert(
          'vless://11111111-2222-3333-4444-555555555555@ep.example.com:2053#x');
      final ep = extractServerEndpoint(jsonEncode(c!.config));
      expect(ep?.host, 'ep.example.com');
      expect(ep?.port, 2053);
    });

    test('returns null on invalid json', () {
      expect(extractServerEndpoint('not json'), isNull);
    });
  });
}
