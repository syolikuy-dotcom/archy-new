import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import '../core/config/app_config.dart';

class ArchysServerDiagnosticReport {
  final String targetUrl;
  final String host;
  final bool reachable;
  final int? statusCode;
  final int? latencyMs;
  final String? serverVersion;
  final List<String> osIpv4;
  final List<String> osIpv6;
  final List<String> dohIpv4;
  final bool usedDoh;
  final String? osDnsError;
  final String? dohError;
  final String? httpError;

  const ArchysServerDiagnosticReport({
    required this.targetUrl,
    required this.host,
    required this.reachable,
    this.statusCode,
    this.latencyMs,
    this.serverVersion,
    this.osIpv4 = const [],
    this.osIpv6 = const [],
    this.dohIpv4 = const [],
    this.usedDoh = false,
    this.osDnsError,
    this.dohError,
    this.httpError,
  });

  String get summaryLine {
    if (reachable) {
      final via = usedDoh ? 'DoH 1.1.1.1' : 'DNS Standar';
      final lat = latencyMs != null ? ' · ${latencyMs}ms' : '';
      return 'Terhubung ($via$lat)';
    }
    if (statusCode != null &&
        (statusCode == 502 ||
            statusCode == 503 ||
            statusCode == 504 ||
            (statusCode! >= 520 && statusCode! <= 530))) {
      return 'DNS & SSL aktif, tetapi server backend VPS sedang offline (HTTP $statusCode)';
    }
    if (httpError != null && httpError!.isNotEmpty) return httpError!;
    return 'Server tidak dapat dijangkau';
  }
}

/// Hardened transport layer for Archys Android/Desktop clients:
/// - Prefers IPv4 to avoid broken mobile carrier IPv6 routes (Cloudflare AAAA stalls)
/// - Automatically falls back to DNS-over-HTTPS (1.1.1.1 / 1.0.0.1 / 8.8.8.8)
///   when ISP DNS blocks, sinkholes, or fails to resolve `.biz.id` domains
/// - Preserves strict TLS verification & SNI (`uri.host`) at all times
class ArchysNetworkClient {
  ArchysNetworkClient._();

  static const String userAgent =
      'ArchysMusic/${AppConfig.appVersion} (Android; Mobile)';

  static final Map<String, ({List<InternetAddress> addresses, DateTime expiresAt})>
      _dohCache = {};
  static final Set<String> _preferDohHosts = <String>{};
  static final Map<String, int> _ipCursor = <String, int>{};

  static bool isHostPreferringDoh(String host) =>
      _preferDohHosts.contains(host.trim().toLowerCase());

  static void markHostNeedsDoh(String host) {
    final clean = host.trim().toLowerCase();
    if (clean.isNotEmpty && _isPublicHostname(clean)) {
      _preferDohHosts.add(clean);
    }
  }

  static void onConnectionFailure(String host, Object err) {
    final clean = host.trim().toLowerCase();
    if (clean.isEmpty) return;
    _ipCursor[clean] = (_ipCursor[clean] ?? 0) + 1;
    if (_isPublicHostname(clean)) {
      _preferDohHosts.add(clean);
    }
  }

  static bool _isPublicHostname(String host) {
    final h = host.trim().toLowerCase();
    if (h.isEmpty || h == 'localhost') return false;
    if (h.endsWith('.local') || h.endsWith('.lan') || h.endsWith('.internal')) {
      return false;
    }
    if (InternetAddress.tryParse(h) != null) return false;
    return h.contains('.');
  }

  static bool _isSuspiciousSinkholeIp(InternetAddress addr, String host) {
    if (!_isPublicHostname(host)) return false;
    if (addr.type != InternetAddressType.IPv4) return false;
    final b = addr.rawAddress;
    if (b.length != 4) return false;
    final b0 = b[0];
    final b1 = b[1];
    // Loopback, unspecified, link-local
    if (b0 == 0 || b0 == 127) return true;
    if (b0 == 169 && b1 == 254) return true;
    // RFC1918 private networks returned for a public domain = captive portal / sinkhole
    if (b0 == 10) return true;
    if (b0 == 192 && b1 == 168) return true;
    if (b0 == 172 && b1 >= 16 && b1 <= 31) return true;
    // CGNAT 100.64.0.0/10
    if (b0 == 100 && b1 >= 64 && b1 <= 127) return true;
    return false;
  }

  static Future<List<InternetAddress>> _queryDohEndpoint(
    String endpointUrl,
    String host,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..userAgent = userAgent;
    try {
      final req = await client
          .getUrl(Uri.parse(endpointUrl))
          .timeout(const Duration(seconds: 4));
      req.headers.set('Accept', 'application/dns-json');
      final res = await req.close().timeout(const Duration(seconds: 4));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return const <InternetAddress>[];
      }
      final body = await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 4));
      final decoded = jsonDecode(body);
      if (decoded is! Map) return const <InternetAddress>[];
      final answers = decoded['Answer'];
      if (answers is! List) return const <InternetAddress>[];

      final out = <InternetAddress>[];
      final seen = <String>{};
      for (final raw in answers) {
        if (raw is! Map) continue;
        final type = (raw['type'] as num?)?.toInt();
        if (type != null && type != 1) continue; // Only A records
        final ipStr = (raw['data'] ?? '').toString().trim();
        final parsed = InternetAddress.tryParse(ipStr);
        if (parsed == null || parsed.type != InternetAddressType.IPv4) continue;
        if (_isSuspiciousSinkholeIp(parsed, host)) continue;
        if (seen.add(parsed.address)) {
          out.add(parsed);
        }
      }
      return out;
    } catch (_) {
      return const <InternetAddress>[];
    } finally {
      client.close(force: true);
    }
  }

  static Future<List<InternetAddress>> resolveViaDoh(
    String host, {
    bool forceRefresh = false,
  }) async {
    final clean = host.trim().toLowerCase();
    if (!_isPublicHostname(clean)) return const <InternetAddress>[];

    final cached = _dohCache[clean];
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().isBefore(cached.expiresAt) &&
        cached.addresses.isNotEmpty) {
      return cached.addresses;
    }

    final qName = Uri.encodeQueryComponent(clean);
    final endpoints = <String>[
      'https://1.1.1.1/dns-query?name=$qName&type=A',
      'https://1.0.0.1/dns-query?name=$qName&type=A',
      'https://8.8.8.8/resolve?name=$qName&type=A',
      'https://dns.google/resolve?name=$qName&type=A',
    ];

    for (final ep in endpoints) {
      final list = await _queryDohEndpoint(ep, clean);
      if (list.isNotEmpty) {
        _dohCache[clean] = (
          addresses: list,
          expiresAt: DateTime.now().add(const Duration(minutes: 5)),
        );
        return list;
      }
    }
    return const <InternetAddress>[];
  }

  static Future<List<InternetAddress>> _resolveCandidates(String host) async {
    final clean = host.trim().toLowerCase();
    final literal = InternetAddress.tryParse(host.trim());
    if (literal != null) return [literal];

    final preferDoh = _preferDohHosts.contains(clean);
    if (preferDoh) {
      final doh = await resolveViaDoh(clean);
      if (doh.isNotEmpty) return doh;
    }

    // Try OS DNS IPv4 first (fast path, skips broken mobile carrier IPv6)
    try {
      final osIpv4 = await InternetAddress.lookup(
        host,
        type: InternetAddressType.IPv4,
      ).timeout(const Duration(seconds: 3));
      final cleanIpv4 = osIpv4
          .where((a) => !_isSuspiciousSinkholeIp(a, clean))
          .toList();
      if (cleanIpv4.isNotEmpty) {
        return cleanIpv4;
      }
    } catch (_) {}

    // OS IPv4 lookup failed or was sinkholed -> automatically fall back to DoH
    if (!preferDoh) {
      final doh = await resolveViaDoh(clean);
      if (doh.isNotEmpty) {
        markHostNeedsDoh(clean);
        return doh;
      }
    }

    // Final fallback for IPv6-only / NAT64 mobile networks
    try {
      final any = await InternetAddress.lookup(
        host,
        type: InternetAddressType.any,
      ).timeout(const Duration(seconds: 3));
      if (any.isNotEmpty) return any;
    } catch (_) {}

    return const <InternetAddress>[];
  }

  static HttpClient createHttpClient({
    Duration connectTimeout = const Duration(seconds: 15),
  }) {
    final client = HttpClient()
      ..connectionTimeout = connectTimeout
      ..idleTimeout = const Duration(seconds: 15)
      ..userAgent = userAgent;

    client.connectionFactory = (
      Uri uri,
      String? proxyHost,
      int? proxyPort,
    ) async {
      final defaultPort = uri.hasPort
          ? uri.port
          : (uri.scheme == 'https' ? 443 : 80);

      if (proxyHost != null && proxyHost.isNotEmpty) {
        return Socket.startConnect(proxyHost, proxyPort ?? defaultPort);
      }

      final candidates = await _resolveCandidates(uri.host);
      if (candidates.isEmpty) {
        return Socket.startConnect(uri.host, defaultPort);
      }

      final key = uri.host.toLowerCase();
      final idx = (_ipCursor[key] ?? 0) % candidates.length;
      final picked = candidates[idx];
      return Socket.startConnect(picked, defaultPort);
    };

    return client;
  }

  static void configureDio(
    Dio dio, {
    Duration connectTimeout = const Duration(seconds: 15),
  }) {
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => createHttpClient(connectTimeout: connectTimeout),
    );
  }

  static Future<ArchysServerDiagnosticReport> runDiagnostics(
    String rawBaseUrl, {
    String apiKey = '',
  }) async {
    final normalizedUrl = AppConfig.sanitizeCompiledUrl(rawBaseUrl);
    final uri = Uri.tryParse(normalizedUrl);
    final host = uri?.host ?? '';

    var osIpv4 = <String>[];
    var osIpv6 = <String>[];
    var dohIpv4 = <String>[];
    String? osDnsError;
    String? dohError;
    String? httpError;
    int? statusCode;
    int? latencyMs;
    String? serverVersion;
    var reachable = false;

    if (host.isNotEmpty && InternetAddress.tryParse(host) == null) {
      try {
        final v4 = await InternetAddress.lookup(
          host,
          type: InternetAddressType.IPv4,
        ).timeout(const Duration(seconds: 3));
        osIpv4 = v4.map((e) => e.address).toList();
      } catch (e) {
        osDnsError = e.toString();
      }

      try {
        final v6 = await InternetAddress.lookup(
          host,
          type: InternetAddressType.IPv6,
        ).timeout(const Duration(seconds: 3));
        osIpv6 = v6.map((e) => e.address).toList();
      } catch (_) {}

      try {
        final doh = await resolveViaDoh(host, forceRefresh: true);
        dohIpv4 = doh.map((e) => e.address).toList();
        if (dohIpv4.isEmpty) {
          dohError = 'DoH tidak mengembalikan IPv4';
        }
      } catch (e) {
        dohError = e.toString();
      }
    }

    final dio = Dio(
      BaseOptions(
        baseUrl: normalizedUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Accept': 'application/json',
          'User-Agent': userAgent,
          if (apiKey.trim().isNotEmpty) 'X-API-Key': apiKey.trim(),
        },
      ),
    );
    configureDio(dio, connectTimeout: const Duration(seconds: 10));

    final sw = Stopwatch()..start();
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final res = await dio.get<dynamic>(
          '/api/node/info',
          options: attempt == 0
              ? null
              : Options(headers: {'Connection': 'close'}),
        );
        sw.stop();
        latencyMs = sw.elapsedMilliseconds;
        statusCode = res.statusCode;
        if (res.data is Map) {
          final map = Map<String, dynamic>.from(res.data as Map);
          serverVersion = map['version']?.toString();
        }
        reachable = (statusCode ?? 0) >= 200 && (statusCode ?? 0) < 300;
        httpError = null;
        break;
      } catch (e) {
        if (attempt == 0 && host.isNotEmpty) {
          onConnectionFailure(host, e);
          continue;
        }
        sw.stop();
        if (e is DioException) {
          statusCode = e.response?.statusCode;
          httpError = (e.error ?? e.message ?? e.toString()).toString();
        } else {
          httpError = e.toString();
        }
      }
    }
    dio.close(force: true);

    return ArchysServerDiagnosticReport(
      targetUrl: normalizedUrl,
      host: host,
      reachable: reachable,
      statusCode: statusCode,
      latencyMs: latencyMs,
      serverVersion: serverVersion,
      osIpv4: osIpv4,
      osIpv6: osIpv6,
      dohIpv4: dohIpv4,
      usedDoh: host.isNotEmpty && isHostPreferringDoh(host),
      osDnsError: osDnsError,
      dohError: dohError,
      httpError: httpError,
    );
  }
}
