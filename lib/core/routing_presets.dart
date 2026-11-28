/// قوانین روتینگ آماده (غیرفعال به‌صورت پیش‌فرض).
/// خروجی هر قانون: proxy (پروکسی اصلی) | direct (مستقیم) | block (مسدود).
class RoutingPreset {
  final String id;
  final String name;
  final String outbound;
  final List<String> ips;
  final List<String> domains;
  final String? port;
  final String? network;

  const RoutingPreset({
    required this.id,
    required this.name,
    required this.outbound,
    this.ips = const [],
    this.domains = const [],
    this.port,
    this.network,
  });

  String get summary {
    final parts = <String>[
      ...ips,
      ...domains,
      if (port != null) 'port $port',
      if (network != null) network!,
    ];
    return '$outbound • ${parts.join(', ')}';
  }
}

const List<RoutingPreset> kRoutingPresets = [
  RoutingPreset(
    id: 'block_udp443',
    name: 'بلاک UDP 443 (QUIC)',
    outbound: 'block',
    port: '443',
    network: 'udp',
  ),
  RoutingPreset(
    id: 'proxy_google',
    name: 'پروکسی Google',
    outbound: 'proxy',
    domains: ['geosite:google'],
  ),
  RoutingPreset(
    id: 'direct_lan_ip',
    name: 'بای‌پس IP محلی',
    outbound: 'direct',
    ips: ['geoip:private'],
  ),
  RoutingPreset(
    id: 'direct_lan_domain',
    name: 'بای‌پس دامنه محلی',
    outbound: 'direct',
    domains: ['geosite:private'],
  ),
  RoutingPreset(
    id: 'direct_cn_dns_ip',
    name: 'بای‌پس DNS عمومی چین (IP)',
    outbound: 'direct',
    ips: [
      '223.5.5.5',
      '223.6.6.6',
      '2400:3200::1',
      '2400:3200:baba::1',
    ],
  ),
  RoutingPreset(
    id: 'direct_cn_dns_domain',
    name: 'بای‌پس DNS عمومی چین (دامنه)',
    outbound: 'direct',
    domains: ['domain:alidns.com', 'domain:doh.pub', 'domain:dot.pub'],
  ),
  RoutingPreset(
    id: 'direct_cn_ip',
    name: 'بای‌پس IP چین',
    outbound: 'direct',
    ips: ['geoip:cn'],
  ),
  RoutingPreset(
    id: 'direct_cn_domain',
    name: 'بای‌پس دامنه چین',
    outbound: 'direct',
    domains: ['geosite:cn'],
  ),
];
