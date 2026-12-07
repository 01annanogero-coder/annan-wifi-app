import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Cloudflare's speed-test endpoints, the same ones speed.cloudflare.com uses.
/// Plain HTTPS, no key, and the upload accepts an arbitrary body.
const String _downUrl = 'https://speed.cloudflare.com/__down';
const String _upUrl = 'https://speed.cloudflare.com/__up';

/// Marker for a user-initiated stop, so it is not reported as a failure.
class _Cancelled implements Exception {
  const _Cancelled();
}

enum SpeedPhase { idle, latency, download, upload, done, stopped, failed }

class SpeedTestResult {
  const SpeedTestResult({
    required this.downloadMbps,
    required this.uploadMbps,
    required this.latencyMs,
    required this.bytesUsed,
    required this.at,
    this.automatic = false,
  });

  final double downloadMbps;
  final double uploadMbps;
  final int latencyMs;
  final int bytesUsed;
  final DateTime at;
  final bool automatic;

  Map<String, dynamic> toJson() => {
        'down': downloadMbps,
        'up': uploadMbps,
        'latency': latencyMs,
        'bytes': bytesUsed,
        'at': at.toIso8601String(),
        'auto': automatic,
      };

  static SpeedTestResult? fromPrefs(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map<String, dynamic>) return null;
      return SpeedTestResult(
        downloadMbps: (j['down'] as num?)?.toDouble() ?? 0,
        uploadMbps: (j['up'] as num?)?.toDouble() ?? 0,
        latencyMs: (j['latency'] as num?)?.toInt() ?? 0,
        bytesUsed: (j['bytes'] as num?)?.toInt() ?? 0,
        at: DateTime.tryParse((j['at'] as String?) ?? '') ?? DateTime.now(),
        automatic: (j['auto'] as bool?) ?? false,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Runs a download/upload/latency test and streams live readings so the gauge
/// can move while data is flowing.
///
/// A full test moves about 12 MB (10 MB down, 2 MB up); a quick test about
/// 5 MB. That is real data off the guest's pass, so automatic runs are throttled
/// by [AppState] and the UI says how much a test will use.
class SpeedTestController extends ChangeNotifier {
  static const int quickDownBytes = 4000000;
  static const int fullDownBytes = 10000000;
  static const int uploadChunk = 512 * 1024;

  SpeedPhase phase = SpeedPhase.idle;
  double liveMbps = 0;
  double? downloadMbps;
  double? uploadMbps;
  int? latencyMs;
  int bytesUsed = 0;
  String? error;
  SpeedTestResult? lastResult;

  bool _cancelled = false;
  http.Client? _client;
  ValueChanged<SpeedTestResult>? onResult;

  bool get running =>
      phase == SpeedPhase.latency ||
      phase == SpeedPhase.download ||
      phase == SpeedPhase.upload;

  bool get hasDownload => downloadMbps != null;

  double get gaugeValue {
    if (running) return liveMbps;
    return downloadMbps ?? 0;
  }

  String get phaseLabel => switch (phase) {
        SpeedPhase.idle => 'Ready',
        SpeedPhase.latency => 'Checking latency\u2026',
        SpeedPhase.download => 'Testing download\u2026',
        SpeedPhase.upload => 'Testing upload\u2026',
        SpeedPhase.done => 'Test complete',
        SpeedPhase.stopped => 'Stopped',
        SpeedPhase.failed => error ?? 'Test failed',
      };

  Future<void> run({bool quick = false, bool automatic = false}) async {
    if (running) return;

    phase = SpeedPhase.latency;
    liveMbps = 0;
    downloadMbps = null;
    uploadMbps = null;
    latencyMs = null;
    bytesUsed = 0;
    error = null;
    _cancelled = false;
    notifyListeners();

    final client = http.Client();
    _client = client;
    try {
      latencyMs = await _latency(client);
      phase = SpeedPhase.download;
      notifyListeners();
      downloadMbps = await _download(
        client,
        quick ? quickDownBytes : fullDownBytes,
        quick ? 6000 : 10000,
      );

      phase = SpeedPhase.upload;
      notifyListeners();
      uploadMbps = await _upload(client, quick ? 2 : 4);

      final result = SpeedTestResult(
        downloadMbps: downloadMbps!,
        uploadMbps: uploadMbps!,
        latencyMs: latencyMs!,
        bytesUsed: bytesUsed,
        at: DateTime.now(),
        automatic: automatic,
      );
      lastResult = result;
      phase = SpeedPhase.done;
      onResult?.call(result);
    } on _Cancelled {
      phase = SpeedPhase.stopped;
    } catch (e) {
      phase = _cancelled ? SpeedPhase.stopped : SpeedPhase.failed;
      if (!_cancelled) error = _message(e);
    } finally {
      _client = null;
      client.close();
      liveMbps = 0;
      notifyListeners();
    }
  }

  void stop() {
    if (!running) return;
    _cancelled = true;
    _client?.close();
    notifyListeners();
  }

  Future<int> _latency(http.Client client) async {
    final samples = <int>[];
    for (var i = 0; i < 3; i++) {
      final watch = Stopwatch()..start();
      final res = await client
          .get(Uri.parse('$_downUrl?bytes=1'))
          .timeout(const Duration(seconds: 8));
      watch.stop();
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      bytesUsed += res.bodyBytes.length;
      samples.add(watch.elapsedMilliseconds);
      if (_cancelled) throw const _Cancelled();
    }
    samples.sort();
    return math.max(1, samples.first);
  }

  Future<double> _download(http.Client client, int limit, int maxMs) async {
    final watch = Stopwatch()..start();
    final request = http.Request('GET', Uri.parse('$_downUrl?bytes=$limit'));
    final response =
        await client.send(request).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');

    var received = 0;
    var lastBytes = 0;
    var lastTick = 0;

    await for (final chunk in response.stream.timeout(const Duration(seconds: 10))) {
      received += chunk.length;
      bytesUsed += chunk.length;
      final now = watch.elapsedMilliseconds;
      if (now - lastTick >= 200) {
        final seconds = (now - lastTick) / 1000.0;
        if (seconds > 0) {
          liveMbps = (received - lastBytes) * 8 / 1000000 / seconds;
          lastBytes = received;
          lastTick = now;
          notifyListeners();
        }
      }
      if (_cancelled) throw const _Cancelled();
      if (received >= limit || now >= maxMs) break;
    }

    final seconds = watch.elapsedMilliseconds / 1000.0;
    if (received <= 0 || seconds <= 0) {
      throw Exception('No data received');
    }
    return received * 8 / 1000000 / seconds;
  }

  Future<double> _upload(http.Client client, int chunks) async {
    // A few separate POSTs give live readings and reuse the warmed HTTPS
    // connection; one huge body would only produce a single final average.
    final body = Uint8List(uploadChunk);
    var totalBytes = 0;
    var totalMs = 0;
    for (var i = 0; i < chunks; i++) {
      final watch = Stopwatch()..start();
      final res = await client
          .post(
            Uri.parse(_upUrl),
            headers: const {'Content-Type': 'application/octet-stream'},
            body: body,
          )
          .timeout(const Duration(seconds: 15));
      watch.stop();
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final ms = math.max(1, watch.elapsedMilliseconds);
      totalBytes += body.length;
      totalMs += ms;
      bytesUsed += body.length;
      liveMbps = body.length * 8 / 1000000 / (ms / 1000.0);
      notifyListeners();
      if (_cancelled) throw const _Cancelled();
    }
    return totalBytes * 8 / 1000000 / (math.max(1, totalMs) / 1000.0);
  }

  String _message(Object e) {
    final text = e.toString();
    if (text.contains('TimeoutException') || text.contains('Timeout')) {
      return 'The test timed out. Check the hotspot and try again.';
    }
    if (text.contains('ClientException') ||
        text.contains('SocketException') ||
        text.contains('Connection')) {
      return 'No internet. If your pass has ended, buy another one and try again.';
    }
    return 'Speed test failed. $text';
  }
}

/// Gauge scale positions, like the speed.cloudflare.com dial: 0, 1, 5, 10, 20,
/// 50, 100+ Mbps in equal segments.
const List<double> speedStops = [0, 1, 5, 10, 20, 50, 100];

double speedGaugeFraction(double mbps) {
  if (mbps <= 0) return 0;
  if (mbps >= speedStops.last) return 1;
  for (var i = 1; i < speedStops.length; i++) {
    if (mbps <= speedStops[i]) {
      final low = speedStops[i - 1];
      final high = speedStops[i];
      final t = (mbps - low) / (high - low);
      return (i - 1 + t) / (speedStops.length - 1);
    }
  }
  return 1;
}

String formatMbps(double value) {
  if (value <= 0) return '0.00';
  if (value >= 100) return value.toStringAsFixed(0);
  if (value >= 10) return value.toStringAsFixed(1);
  return value.toStringAsFixed(2);
}

