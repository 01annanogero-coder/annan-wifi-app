import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'models.dart';
import 'native.dart';
import 'portal_api.dart';

/// Everything the screens read: connection state, live session, settings.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({NativeBridge? bridge}) : bridge = bridge ?? NativeBridge();

  final NativeBridge bridge;

  late SharedPreferences _prefs;
  PortalApi _api = PortalApi(Config.portalUrl);

  String portalUrl = Config.portalUrl;
  String wifiSsid = Config.wifiSsid;
  String wifiPassword = Config.wifiPassword;

  WifiStatus wifi = const WifiStatus();
  bool portalReachable = false;
  bool ready = false;
  bool refreshing = false;
  bool connecting = false;

  WifiSession? session;
  DateTime? lastRefresh;

  bool notificationsAllowed = false;
  bool watchEnabled = false;
  UpdateStatus? update;

  int tabIndex = 0;
  int portalReloadToken = 0;

  String? notice;
  int _noticeSeq = 0;

  String _appVersion = '';
  String? _capturedSessionId;
  String? _lastSessionId;
  String? _adoptTried;
  DateTime? _expiresAt;
  int _seconds = 0;

  Timer? _tick;
  Timer? _poll;
  Timer? _connectTimeout;
  Timer? _noticeTimer;
  bool _foreground = true;
  StreamSubscription<Map<String, dynamic>>? _events;

  // ------------------------------------------------------------------ setup

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    portalUrl = _readPref('portal_url') ?? Config.portalUrl;
    wifiSsid = _readPref('wifi_ssid') ?? Config.wifiSsid;
    wifiPassword = _readPref('wifi_password') ?? Config.wifiPassword;
    _lastSessionId = _readPref('last_session_id');
    _api = PortalApi(portalUrl);

    _events = bridge.events.listen(_onEvent);
    WidgetsBinding.instance.addObserver(this);

    // The local Wi-Fi state is instant; everything network-bound happens after
    // the first frame so the app never sits on the splash screen.
    wifi = await bridge.wifiStatus();
    ready = true;
    _startTimers();
    notifyListeners();

    unawaited(_afterFirstFrame());
  }

  Future<void> _afterFirstFrame() async {
    unawaited(bridge.setPortalUrl(portalUrl));
    _appVersion = await bridge.appVersion();
    notificationsAllowed = await bridge.notificationsAllowed();
    watchEnabled = await bridge.watchEnabled();
    update = await bridge.updateStatus();
    final action = await bridge.consumeAction();
    if (action == 'openPortal') tabIndex = 1;
    notifyListeners();
    await refresh(silent: true);
  }

  String? _readPref(String key) {
    final v = _prefs.getString(key)?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  void _startTimers() {
    _tick?.cancel();
    _poll?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onSecond());
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _onPoll());
  }

  void _onSecond() {
    if (!_foreground) return;
    if (session != null && session!.isActive) notifyListeners();
  }

  Future<void> _onPoll() async {
    if (!_foreground || !ready) return;
    if (!wifi.onWifi && !portalReachable) return;
    await refresh(silent: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      unawaited(_consumeLaunchAction());
      unawaited(refresh(silent: true));
    } else if (state == AppLifecycleState.paused) {
      _foreground = false;
    }
  }

  /// A notification can start the app cold or deliver a new intent while it is
  /// running. Both paths end here, so the portal opens either way.
  Future<void> _consumeLaunchAction() async {
    final action = await bridge.consumeAction();
    if (action == 'openPortal') {
      goTab(1);
      reloadPortal();
    }
  }

  // ------------------------------------------------------------------ reads

  bool get connectedToWifi => wifi.onWifi;

  bool get online => session?.isActive == true && secondsLeft > 0;

  int get secondsLeft {
    if (_expiresAt != null) {
      return math.max(0, _expiresAt!.difference(DateTime.now()).inSeconds);
    }
    return _seconds;
  }

  String get appVersion => _appVersion.isEmpty ? Config.version : _appVersion;

  String get wifiName => wifiSsid.isEmpty ? 'Wi-Fi' : wifiSsid;

  bool get needsPass => session == null || session!.isOver;

  // ---------------------------------------------------------------- actions

  Future<void> refresh({bool silent = false}) async {
    if (refreshing) return;
    refreshing = true;
    if (!silent) notifyListeners();
    try {
      wifi = await bridge.wifiStatus();

      final checks = await Future.wait<bool>([
        _api.ping(),
        bridge.portalReachable(),
      ]);
      final reachable = checks[0] || checks[1];
      portalReachable = reachable;

      if (reachable) {
        // Both start together; each has a short timeout of its own.
        final wifiFuture = _api.wifi();
        final sessionFuture = _api.me();
        final info = await wifiFuture;
        if (info != null) await _mergeWifi(info);
        var s = await sessionFuture;
        s ??= await _recoverSession();
        _applySession(s);
        lastRefresh = DateTime.now();
      } else if (!wifi.onWifi) {
        _applySession(null);
      }
      if (!reachable) _adoptTried = null;
    } finally {
      refreshing = false;
      notifyListeners();
    }
  }

  Future<void> _mergeWifi(WifiInfo info) async {
    var changed = false;
    if (info.ssid.isNotEmpty && info.ssid != wifiSsid) {
      wifiSsid = info.ssid;
      await _prefs.setString('wifi_ssid', info.ssid);
      changed = true;
    }
    if (info.password.isNotEmpty && info.password != wifiPassword) {
      wifiPassword = info.password;
      await _prefs.setString('wifi_password', info.password);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void _applySession(WifiSession? s) {
    session = s;
    if (s != null && s.id.isNotEmpty && s.id != _lastSessionId) {
      _lastSessionId = s.id;
      unawaited(_prefs.setString('last_session_id', s.id));
    }
    if (s != null && s.isActive) {
      _seconds = s.secondsLeft;
      _expiresAt = DateTime.now().add(Duration(seconds: s.secondsLeft));
    } else {
      _seconds = s?.secondsLeft ?? 0;
      _expiresAt = null;
    }
  }

  /// The phone's address can change when Android rejoins the hotspot (it
  /// randomises the MAC per network). The portal keys passes by address, so
  /// ask it to re-key the pass this app remembers.
  Future<WifiSession?> _recoverSession() async {
    final sid = _lastSessionId;
    if (sid == null || sid.isEmpty || _adoptTried == sid) return null;
    _adoptTried = sid;
    final result = await _api.adopt(sid);
    if (result.session != null) return result.session;
    if (result.rejected) {
      _lastSessionId = null;
      await _prefs.remove('last_session_id');
    }
    return null;
  }

  Future<void> connect() async {
    if (connecting) return;
    if (portalReachable) {
      goTab(1);
      reloadPortal();
      return;
    }
    connecting = true;
    _adoptTried = null;
    _flash('Opening $wifiName\u2026');
    notifyListeners();
    await bridge.connect(wifiSsid, wifiPassword);
    _connectTimeout?.cancel();
    _connectTimeout = Timer(const Duration(seconds: 130), () {
      if (!connecting) return;
      connecting = false;
      _flash('Could not join $wifiName automatically. You can also pick it in Wi-Fi settings.');
      notifyListeners();
    });
  }

  Future<void> disconnect() async {
    await bridge.disconnect();
    await refresh();
  }

  void goTab(int index) {
    tabIndex = index;
    notifyListeners();
  }

  void reloadPortal() {
    portalReloadToken++;
    notifyListeners();
  }

  /// The WebView moved: capture `/session/<id>` so live stats start polling it.
  void captureUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final segs = uri.pathSegments;
    if (segs.length >= 2 && segs[0] == 'session') {
      final id = segs[1];
      if (id.isNotEmpty && id != _capturedSessionId) {
        _capturedSessionId = id;
        _lastSessionId = id;
        _adoptTried = null;
        unawaited(_prefs.setString('last_session_id', id));
        unawaited(_pollSession(id));
      }
    }
  }

  Future<void> _pollSession(String id) async {
    final s = await _api.session(id);
    if (s != null) {
      _applySession(s);
      lastRefresh = DateTime.now();
      notifyListeners();
    }
  }

  Future<void> setPortalUrl(String url) async {
    final clean = url.trim();
    if (clean.isEmpty) return;
    portalUrl = clean.endsWith('/') ? clean.substring(0, clean.length - 1) : clean;
    _api = PortalApi(portalUrl);
    await _prefs.setString('portal_url', portalUrl);
    await bridge.setPortalUrl(portalUrl);
    await refresh();
    notifyListeners();
  }

  Future<void> setWatchEnabled(bool enabled) async {
    if (enabled && !notificationsAllowed) {
      _pendingWatchEnable = true;
      await requestNotifications();
      _flash('Allow notifications, then background alerts will start.');
      notifyListeners();
      return;
    }
    await _applyWatch(enabled);
  }

  Future<void> _applyWatch(bool enabled) async {
    await bridge.setWatchEnabled(enabled);
    final actual = await bridge.watchEnabled();
    watchEnabled = actual;
    if (!enabled) {
      _flash('Background alerts off.');
    } else if (actual) {
      _flash('Background alerts on. You will hear about joins, low data and expiry.');
    } else {
      _flash('Android did not start the background monitor. Try again from Settings.');
    }
    notifyListeners();
  }

  bool _pendingWatchEnable = false;

  Future<void> requestNotifications() async {
    await bridge.requestNotifications();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    notificationsAllowed = await bridge.notificationsAllowed();
    notifyListeners();
  }

  Future<void> checkUpdate() async {
    update = UpdateStatus(current: update?.current ?? appVersion, checking: true);
    notifyListeners();
    update = await bridge.checkForUpdate();
    notifyListeners();
  }

  Future<void> installUpdate() async {
    await bridge.installUpdate();
  }

  Future<void> sendTestNotification() async {
    await bridge.showNotification(
      id: 91,
      channel: 'usage_alerts',
      title: 'Annan Wi-Fi test alert',
      body: 'Notifications work. You will get this when data or time runs low.',
    );
  }

  Future<void> shareWifi() async {
    if (wifiPassword.isEmpty) {
      _flash('Password not known yet \u2014 join the hotspot once to fetch it.');
      notifyListeners();
      return;
    }
    await bridge.shareText(
        'Join "$wifiSsid"\nPassword: $wifiPassword\nOr open $portalUrl');
  }

  Future<void> sharePortal() async {
    await bridge.shareText('Annan Wi-Fi \u2014 buy a pass here: $portalUrl');
  }

  void clearNotice() {
    notice = null;
    notifyListeners();
  }

  void _flash(String message) {
    notice = message;
    _noticeSeq++;
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(seconds: 8), () {
      if (notice == message) {
        notice = null;
        notifyListeners();
      }
    });
  }

  int get noticeSeq => _noticeSeq;

  // ----------------------------------------------------------------- events

  void _onEvent(Map<String, dynamic> e) {
    final type = e['type'];
    if (type == 'wifi') {
      connecting = false;
      _connectTimeout?.cancel();
      final ok = e['connected'] == true;
      if (ok) {
        wifi = WifiStatus(onWifi: true, metered: wifi.metered, bound: true);
        portalReachable = true;
        _flash('Connected to ${e['ssid'] ?? wifiName}. Opening the portal\u2026');
        goTab(1);
        reloadPortal();
        unawaited(refresh(silent: true));
      } else {
        final reason = (e['reason'] ?? '').toString();
        _flash(reason == 'cancelled'
            ? 'Connection cancelled.'
            : 'Could not join $wifiName${reason.isEmpty ? '' : ' ($reason)'}.');
      }
    } else if (type == 'permission') {
      notificationsAllowed = e['notifications'] == true;
      if (notificationsAllowed && _pendingWatchEnable) {
        _pendingWatchEnable = false;
        unawaited(_applyWatch(true));
      }
    } else if (type == 'update') {
      update = UpdateStatus.fromJson(e);
      if (update?.ready == true) {
        _flash('Update ${update?.latest} downloaded. Open Settings to install it.');
      }
    } else if (type == 'action') {
      if (e['action'] == 'openPortal') goTab(1);
    } else if (type == 'watch') {
      watchEnabled = e['enabled'] == true;
    }
    notifyListeners();
  }

  Future<void> openUrl(String url) => bridge.openUrl(url);

  Future<void> openWifiSettings() => bridge.openWifiSettings();

  @override
  void dispose() {
    _tick?.cancel();
    _poll?.cancel();
    _connectTimeout?.cancel();
    _noticeTimer?.cancel();
    _events?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
