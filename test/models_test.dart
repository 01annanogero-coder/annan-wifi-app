import 'package:annan_wifi/core/format.dart';
import 'package:annan_wifi/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatLeft', () {
    test('formats days, hours, minutes and seconds', () {
      expect(formatLeft(0), '0m');
      expect(formatLeft(45), '45s');
      expect(formatLeft(200), '3m 20s');
      expect(formatLeft(2 * 3600 + 14 * 60), '2h 14m');
      expect(formatLeft(3 * 86400 + 4 * 3600), '3d 4h');
    });
  });

  group('formatData', () {
    test('switches to GB above 1024 MB', () {
      expect(formatData(927.4), '927 MB');
      expect(formatData(1536), '1.5 GB');
      expect(formatData(10 * 1024), '10 GB');
    });
  });

  group('WifiSession', () {
    test('parses the portal JSON shape', () {
      final s = WifiSession.fromJson({
        'id': 'abc',
        'status': 'active',
        'plan_code': 'day',
        'plan': 'Day Pass',
        'price': 50,
        'data_mb': 1500,
        'mb_used': 927.4,
        'data_left_mb': 572.6,
        'percent_used': 62,
        'seconds_left': 3600,
        'expires_at': '2026-12-08 07:31:41',
        'phone': '254712***78',
        'receipt': 'UL6BP525KF',
      });
      expect(s.isActive, isTrue);
      expect(s.planName, 'Day Pass');
      expect(s.percentUsed, 62);
      expect(s.mbUsed, closeTo(927.4, 0.01));
      expect(s.secondsLeft, 3600);
    });

    test('clamps out-of-range percentages', () {
      final s = WifiSession.fromJson({'percent_used': 140, 'seconds_left': -20});
      expect(s.percentUsed, 100);
      expect(s.secondsLeft, 0);
    });
  });

  group('UpdateStatus', () {
    test('offers a newer release', () {
      const update = UpdateStatus(current: '1.0.2', latest: '1.1.0');
      expect(update.hasUpdate, isTrue);
    });

    test('never offers an older release as an update', () {
      const update = UpdateStatus(current: '1.1.0', latest: '1.0.2');
      expect(update.hasUpdate, isFalse);
    });

    test('compares numeric parts, not strings', () {
      const update = UpdateStatus(current: '1.2.9', latest: '1.2.10');
      expect(update.hasUpdate, isTrue);
    });
  });

  group('WifiInfo', () {
    test('builds the standard WIFI: QR payload', () {
      const info = WifiInfo(
        ssid: 'ANNAN-WiFi',
        password: 'example123',
        security: 'WPA2',
        portalUrl: 'http://192.168.137.1:8080',
      );
      expect(info.qrData, 'WIFI:T:WPA;S:ANNAN-WiFi;P:example123;;');
    });

    test('open networks carry no password', () {
      const info = WifiInfo(
        ssid: 'Cafe',
        password: '',
        security: 'nopass',
        portalUrl: 'http://example.test',
      );
      expect(info.qrData, 'WIFI:T:nopass;S:Cafe;P:;;');
    });
  });
}

