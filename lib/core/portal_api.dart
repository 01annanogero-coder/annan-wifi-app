import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Thin client for the portal's JSON API (`app/portal.py`).
class PortalApi {
  PortalApi(String baseUrl, {this.device = ''}) : baseUrl = _normalise(baseUrl);

  final String baseUrl;

  /// Stable per-install id. The portal uses it to keep a pass attached to this
  /// phone when Android hands it a new address after reconnecting.
  final String device;

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Cache-Control': 'no-cache',
        if (device.isNotEmpty) 'X-Device': device,
      };

  static String _normalise(String url) {
    var u = url.trim();
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  Future<Map<String, dynamic>?> _get(String path,
      {Duration timeout = const Duration(seconds: 3)}) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl$path'), headers: _headers)
          .timeout(timeout);
      if (res.statusCode != 200) return null;
      final body = jsonDecode(res.body);
      return body is Map<String, dynamic> ? body : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> ping({Duration timeout = const Duration(seconds: 2500)}) async {
    final j = await _get('/api/ping', timeout: timeout);
    return j != null && j['ok'] == true;
  }

  Future<WifiInfo?> wifi() async {
    final j = await _get('/api/wifi');
    if (j == null || j['ok'] != true) return null;
    final info = WifiInfo.fromJson(j);
    return info.ssid.isEmpty ? null : info;
  }

  Future<List<Plan>?> plans() async {
    final j = await _get('/api/plans');
    final list = j?['plans'];
    if (list is List) {
      return list
          .whereType<Map<String, dynamic>>()
          .map(Plan.fromJson)
          .toList(growable: false);
    }
    return null;
  }

  Future<WifiSession?> me() async {
    final j = await _get('/api/me');
    final s = j?['session'];
    if (s is Map<String, dynamic>) return WifiSession.fromJson(s);
    return null;
  }

  Future<WifiSession?> session(String id) async {
    if (id.isEmpty) return null;
    final j = await _get('/api/session/$id');
    final s = j?['session'];
    if (s is Map<String, dynamic>) return WifiSession.fromJson(s);
    return null;
  }

  /// Re-keys an active pass to this phone after it comes back on a new
  /// address. Returns the recovered session, or null plus whether the server
  /// definitively rejected it (expired, used up, unknown) rather than being
  /// unreachable for a moment.
  Future<AdoptResult> adopt(String id) async {
    if (id.isEmpty) return const AdoptResult(null, false);
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/adopt'),
            headers: {
              'Content-Type': 'application/json',
              ..._headers,
            },
            body: jsonEncode({'session': id}),
          )
          .timeout(const Duration(seconds: 4));
      final body = jsonDecode(res.body);
      if (body is Map<String, dynamic>) {
        final s = body['session'];
        if (s is Map<String, dynamic>) return AdoptResult(WifiSession.fromJson(s), false);
      }
      return AdoptResult(null, res.statusCode == 404 || res.statusCode == 409);
    } catch (_) {
      return const AdoptResult(null, false);
    }
  }
}

class AdoptResult {
  const AdoptResult(this.session, this.rejected);

  final WifiSession? session;
  final bool rejected;
}
