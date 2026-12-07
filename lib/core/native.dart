import 'dart:async';

import 'package:flutter/services.dart';

import 'models.dart';

class WifiStatus {
  const WifiStatus({
    this.onWifi = false,
    this.metered = false,
    this.bound = false,
    this.connecting = false,
  });

  final bool onWifi;
  final bool metered;
  final bool bound;
  final bool connecting;

  factory WifiStatus.fromMap(Map<dynamic, dynamic>? m) => WifiStatus(
        onWifi: (m?['onWifi'] as bool?) ?? false,
        metered: (m?['metered'] as bool?) ?? false,
        bound: (m?['bound'] as bool?) ?? false,
        connecting: (m?['connecting'] as bool?) ?? false,
      );
}

/// Every Android-only capability lives behind these channels.
///
/// There is a Dart-only fallback for every call so the app still runs (and
/// tests still pass) on a host without the native side.
class NativeBridge {
  static const MethodChannel _wifi = MethodChannel('annan/wifi');
  static const MethodChannel _notify = MethodChannel('annan/notify');
  static const MethodChannel _watch = MethodChannel('annan/watch');
  static const MethodChannel _update = MethodChannel('annan/update');
  static const MethodChannel _app = MethodChannel('annan/app');
  static const EventChannel _events = EventChannel('annan/events');

  Stream<Map<String, dynamic>> get events => _events
      .receiveBroadcastStream()
      .where((e) => e is Map)
      .map((e) => Map<String, dynamic>.from(e as Map));

  Future<WifiStatus> wifiStatus() async {
    try {
      final m = await _wifi.invokeMethod<Map>('status');
      return WifiStatus.fromMap(m);
    } catch (_) {
      return const WifiStatus();
    }
  }

  Future<bool> portalReachable() async {
    try {
      return await _wifi.invokeMethod<bool>('reachable') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Asks Android to connect. The result arrives as a `wifi` event, because
  /// Android shows its own confirmation dialog for the network.
  Future<void> connect(String ssid, String password) async {
    try {
      await _wifi.invokeMethod<void>('connect', {'ssid': ssid, 'password': password});
    } catch (_) {}
  }

  Future<void> disconnect() async {
    try {
      await _wifi.invokeMethod<void>('disconnect');
    } catch (_) {}
  }

  Future<void> setPortalUrl(String url) async {
    try {
      await _wifi.invokeMethod<void>('setPortalUrl', {'url': url});
    } catch (_) {}
  }

  Future<void> openWifiSettings() async {
    try {
      await _wifi.invokeMethod<void>('openWifiSettings');
    } catch (_) {}
  }

  Future<bool> shareText(String text) async {
    try {
      return await _wifi.invokeMethod<bool>('share', {'text': text}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openUrl(String url) async {
    try {
      await _app.invokeMethod<void>('openUrl', {'url': url});
    } catch (_) {}
  }

  Future<bool> notificationsAllowed() async {
    try {
      return await _notify.invokeMethod<bool>('allowed') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Shows the Android permission prompt. The outcome arrives as a
  /// `permission` event.
  Future<void> requestNotifications() async {
    try {
      await _notify.invokeMethod<void>('request');
    } catch (_) {}
  }

  Future<void> showNotification({
    required int id,
    required String channel,
    required String title,
    required String body,
  }) async {
    try {
      await _notify.invokeMethod<void>('show', {
        'id': id,
        'channel': channel,
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }

  Future<bool> watchEnabled() async {
    try {
      return await _watch.invokeMethod<bool>('enabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setWatchEnabled(bool enabled) async {
    try {
      return await _watch.invokeMethod<bool>('set', {'enabled': enabled}) ?? enabled;
    } catch (_) {
      return false;
    }
  }

  Future<UpdateStatus> updateStatus() async {
    try {
      final m = await _update.invokeMethod<Map>('status');
      if (m == null) return const UpdateStatus(current: '');
      return UpdateStatus.fromJson(Map<String, dynamic>.from(m));
    } catch (_) {
      return const UpdateStatus(current: '');
    }
  }

  Future<UpdateStatus> checkForUpdate() async {
    try {
      final m = await _update.invokeMethod<Map>('check');
      if (m == null) return const UpdateStatus(current: '');
      return UpdateStatus.fromJson(Map<String, dynamic>.from(m));
    } catch (_) {
      return const UpdateStatus(current: '');
    }
  }

  Future<void> installUpdate() async {
    try {
      await _update.invokeMethod<void>('install');
    } catch (_) {}
  }

  Future<void> openInstallSettings() async {
    try {
      await _update.invokeMethod<void>('openInstallSettings');
    } catch (_) {}
  }

  /// True when Android may still stop the app in the background.
  Future<bool> batteryOptimized() async {
    try {
      return await _app.invokeMethod<bool>('batteryOptimized') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android's "allow background activity" prompt for this app.
  Future<void> requestIgnoreBattery() async {
    try {
      await _app.invokeMethod<void>('requestIgnoreBattery');
    } catch (_) {}
  }

  Future<void> openAppSettings() async {
    try {
      await _app.invokeMethod<void>('openAppSettings');
    } catch (_) {}
  }

  Future<String> appVersion() async {
    try {
      return await _app.invokeMethod<String>('version') ?? '';
    } catch (_) {
      return '';
    }
  }

  /// A notification launched the app cold: "openPortal" or null.
  Future<String?> consumeAction() async {
    try {
      return await _app.invokeMethod<String>('consumeAction');
    } catch (_) {
      return null;
    }
  }
}
