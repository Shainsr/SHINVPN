import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shin_vpn/parsing/import_engine.dart';

void main() {
  test('extracts one link per line', () {
    final out = extractEntries(
        'vless://uuid@host:443?type=ws#one\nvmess://invalid-but-extracted');
    expect(out.links.length, 2);
  });

  test('extracts multiple links on a single line', () {
    final out = extractEntries(
        'vless://uuid@a.com:443#one vless://uuid@b.com:443#two');
    expect(out.links.length, 2);
  });

  test('detects html response', () {
    final out = extractEntries('<!DOCTYPE html><html><body>hi</body></html>');
    expect(out.looksLikeHtml, isTrue);
    expect(out.links, isEmpty);
  });

  test('detects clash yaml', () {
    final out = extractEntries('port: 7890\nproxies:\n  - name: a');
    expect(out.looksLikeClash, isTrue);
  });

  test('extracts links from base64 wrapped subscription', () {
    final body = base64.encode(utf8.encode(
        'vless://uuid@example.com:443?type=ws#A\ntrojan://pw@t.com:443#B'));
    final out = extractEntries(body);
    expect(out.links.length, 2);
  });

  test('buildImport parses vless links', () {
    final report = buildImport(
      'vless://11111111-2222-3333-4444-555555555555@example.com:443?type=ws&security=tls#Imported',
      subId: 's1',
      subName: 'Sub One',
    );
    expect(report.added, 1);
    expect(report.failed, 0);
    final s = report.servers.first;
    expect(s.subId, 's1');
    expect(s.subName, 'Sub One');
    expect(s.remark, 'Imported');
    expect(s.fullJsonConfig, contains('example.com'));
  });

  test('buildImport dedups identical links', () {
    final line =
        'vless://11111111-2222-3333-4444-555555555555@dup.com:443#dup';
    final report = buildImport('$line\n$line', subId: 's1', subName: 'S');
    expect(report.added, 1);
  });

  test('buildImport counts unsupported schemes', () {
    final report = buildImport('hy2://whatever@host:443#hysteria2',
        subId: 's1', subName: 'S');
    expect(report.unsupported['hy2'], 1);
    expect(report.added, 0);
  });

  test('resolveSubscriptionCandidateUrls includes new-url and fallback', () {
    final candidates = resolveSubscriptionCandidateUrls(
      'https://sub.example.com/main?new-url=https://n.example.com/x',
      'https://fb.example.com/y',
    );
    expect(candidates, [
      'https://n.example.com/x',
      'https://sub.example.com/main?new-url=https://n.example.com/x',
      'https://fb.example.com/y',
    ]);
  });
}
