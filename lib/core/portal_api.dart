import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Thin client for the portal's JSON API (`app/portal.py`).
class PortalApi {
  PortalApi(String baseUrl) : baseUrl = _normalise(baseUrl);

  final String baseUrl;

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
          .get(Uri.parse('$baseUrl$path'), headers: const {
            'Accept': 'application/json',
            'Cache-Control': 'no-cache',
          })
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
}
