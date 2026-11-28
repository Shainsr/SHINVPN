import 'dart:convert';
import 'dart:io';

import 'link_parser.dart';

class ParsedRoutingRuleset {
  final String name;
  final List<String> directIps;
  final List<String> directDomains;

  const ParsedRoutingRuleset({
    required this.name,
    required this.directIps,
    required this.directDomains,
  });
}

/// پارسر قوانین روتینگ سفارشی: لینک happ://routing/add/... یا JSON یا CIDR خام.
ParsedRoutingRuleset? parseRoutingInput(String rawInput) {
  final text = rawInput.trim();
  if (text.isEmpty) return null;

  final ips = <String>{};
  final domains = <String>{};
  var name = 'قوانین روتینگ سفارشی';

  String? jsonText;
  if (text.toLowerCase().startsWith('happ://routing/')) {
    var payload = text.substring('happ://routing/'.length);
    if (payload.toLowerCase().startsWith('add/')) {
      payload = payload.substring(4);
    }
    final hashIdx = payload.indexOf('#');
    if (hashIdx >= 0) {
      final frag = LinkParser.safeDecode(payload.substring(hashIdx + 1)).trim();
      if (frag.isNotEmpty) name = frag;
      payload = payload.substring(0, hashIdx);
    }
    final qIdx = payload.indexOf('?');
    if (qIdx >= 0) payload = payload.substring(0, qIdx);
    jsonText = LinkParser.decodeBase64Loose(LinkParser.safeDecode(payload));
  } else if (text.startsWith('{')) {
    jsonText = text;
  } else {
    final decoded = LinkParser.decodeBase64Loose(text);
    if (decoded != null && decoded.trim().startsWith('{')) {
      jsonText = decoded;
    }
  }

  void addIpCandidate(String raw) {
    final s = raw.trim().replaceAll(r'\/', '/');
    if (s.isEmpty) return;
    final lower = s.toLowerCase();
    if (lower.startsWith('geoip:')) {
      if (RegExp(r'^geoip:[a-z0-9_-]+$').hasMatch(lower)) ips.add(lower);
      return;
    }
    final slash = s.indexOf('/');
    final hostPart = slash > 0 ? s.substring(0, slash) : s;
    final prefixPart = slash > 0 ? int.tryParse(s.substring(slash + 1)) : null;
    if (slash > 0 &&
        (prefixPart == null || prefixPart < 0 || prefixPart > 128)) {
      return;
    }
    // محدودهٔ پیشوند: IPv4 حداکثر /32 و IPv6 حداکثر /128
    if (prefixPart != null && hostPart.contains('.')) {
      final isIpv4 = InternetAddress.tryParse(hostPart)?.type ==
          InternetAddressType.IPv4;
      if (isIpv4 && prefixPart > 32) return;
    }
    if (InternetAddress.tryParse(hostPart) != null) {
      ips.add(s);
    }
  }

  void addDomainCandidate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return;
    final lower = s.toLowerCase();
    if (lower.startsWith('geosite:')) {
      if (RegExp(r'^geosite:[a-z0-9_.-]+$').hasMatch(lower)) {
        domains.add(lower);
      }
      return;
    }
    if (lower.startsWith('regexp:') ||
        lower.startsWith('domain:') ||
        lower.startsWith('full:') ||
        lower.startsWith('keyword:')) {
      domains.add(s);
      return;
    }
    if (s.contains('.') && !s.contains(' ') && !s.contains('/')) {
      domains.add('domain:$s');
    }
  }

  if (jsonText != null) {
    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is Map) {
        final rawName =
            (decoded['Name'] ?? decoded['name'] ?? '').toString().trim();
        if (rawName.isNotEmpty) name = rawName;

        for (final key in [
          'DirectIp', 'directIp', 'direct_ip', 'ip',
          'DirectIP', 'directIps', 'direct_ips'
        ]) {
          final list = decoded[key];
          if (list is List) {
            for (final item in list) {
              addIpCandidate(item.toString());
            }
          }
        }
        for (final key in [
          'DirectSites',
          'directSites',
          'direct_sites',
          'DirectDomain',
          'directDomain',
          'directDomains',
          'direct_domains',
          'domain',
        ]) {
          final list = decoded[key];
          if (list is List) {
            for (final item in list) {
              addDomainCandidate(item.toString());
            }
          }
        }
      }
    } catch (_) {
      return null;
    }
  } else {
    for (final token in text.split(RegExp(r'[\r\n,;]+'))) {
      final t = token.trim();
      if (t.isEmpty || t.startsWith('#')) continue;
      final before = ips.length;
      addIpCandidate(t);
      if (ips.length == before) {
        addDomainCandidate(t);
      }
    }
  }

  if (ips.isEmpty && domains.isEmpty) return null;
  return ParsedRoutingRuleset(
    name: name,
    directIps: ips.toList(),
    directDomains: domains.toList(),
  );
}
