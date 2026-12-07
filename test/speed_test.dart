import 'dart:convert';

import 'package:annan_wifi/core/speed_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('speedGaugeFraction', () {
    test('maps the dial stops to equal segments', () {
      expect(speedGaugeFraction(0), 0);
      expect(speedGaugeFraction(1), closeTo(1 / 6, 0.001));
      expect(speedGaugeFraction(5), closeTo(2 / 6, 0.001));
      expect(speedGaugeFraction(10), closeTo(3 / 6, 0.001));
      expect(speedGaugeFraction(20), closeTo(4 / 6, 0.001));
      expect(speedGaugeFraction(50), closeTo(5 / 6, 0.001));
      expect(speedGaugeFraction(100), 1);
    });

    test('interpolates between stops and clamps outside the dial', () {
      // 3 Mbps is halfway between the 1 and 5 stops.
      expect(speedGaugeFraction(3), closeTo(1.5 / 6, 0.001));
      expect(speedGaugeFraction(250), 1);
      expect(speedGaugeFraction(-4), 0);
    });
  });

  group('formatMbps', () {
    test('uses more precision for slow links', () {
      expect(formatMbps(0), '0.00');
      expect(formatMbps(0.5), '0.50');
      expect(formatMbps(5.06), '5.06');
      expect(formatMbps(12.34), '12.3');
      expect(formatMbps(120.4), '120');
    });
  });

  group('SpeedTestResult', () {
    test('round-trips through the prefs string', () {
      final at = DateTime(2026, 12, 7, 14, 30);
      final result = SpeedTestResult(
        downloadMbps: 12.4,
        uploadMbps: 4.8,
        latencyMs: 38,
        bytesUsed: 12000000,
        at: at,
        automatic: true,
      );
      final restored = SpeedTestResult.fromPrefs(jsonEncode(result.toJson()));
      expect(restored, isNotNull);
      expect(restored!.downloadMbps, 12.4);
      expect(restored.uploadMbps, 4.8);
      expect(restored.latencyMs, 38);
      expect(restored.bytesUsed, 12000000);
      expect(restored.at, at);
      expect(restored.automatic, isTrue);
    });

    test('ignores missing or broken values', () {
      expect(SpeedTestResult.fromPrefs(null), isNull);
      expect(SpeedTestResult.fromPrefs('not json'), isNull);
    });
  });
}
