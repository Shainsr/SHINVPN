import 'package:flutter_test/flutter_test.dart';
import 'package:shin_vpn/core/constants.dart';
import 'package:shin_vpn/parsing/routing_rules.dart';

void main() {
  test('parses the builtin Iran happ routing link', () {
    final r = parseRoutingInput(kBuiltinIranRoutingLink);
    expect(r, isNotNull);
    expect(r!.name, contains('IRAN'));
    expect(r.directIps, isNotEmpty);
    expect(r.directIps.any((ip) => ip.startsWith('geoip:')), isTrue);
    expect(r.directDomains.any((d) => d.startsWith('geosite:')), isTrue);
  });

  test('parses raw CIDR list', () {
    final r = parseRoutingInput('2.144.0.0/14\n192.168.0.0/16\nexample.com');
    expect(r, isNotNull);
    expect(r!.directIps, containsAll(['2.144.0.0/14', '192.168.0.0/16']));
    expect(r.directDomains, contains('domain:example.com'));
  });

  test('rejects invalid CIDR prefix', () {
    final r = parseRoutingInput('2.144.0.0/99');
    expect(r, isNull);
  });

  test('parses plain JSON ruleset', () {
    final r = parseRoutingInput('{"Name":"Custom","DirectIp":["10.0.0.0/8"],'
        '"DirectSites":["geosite:category-ir"]}');
    expect(r, isNotNull);
    expect(r!.name, 'Custom');
    expect(r.directIps, contains('10.0.0.0/8'));
    expect(r.directDomains, contains('geosite:category-ir'));
  });
}
