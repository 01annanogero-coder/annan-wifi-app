class WifiInfo {
  const WifiInfo({
    required this.ssid,
    required this.password,
    required this.security,
    required this.portalUrl,
  });

  final String ssid;
  final String password;
  final String security;
  final String portalUrl;

  factory WifiInfo.fromJson(Map<String, dynamic> j) => WifiInfo(
        ssid: (j['ssid'] as String?) ?? '',
        password: (j['password'] as String?) ?? '',
        security: (j['security'] as String?) ?? 'WPA2',
        portalUrl: (j['portal_url'] as String?) ?? '',
      );

  /// Standard QR payload that Android and iOS cameras understand.
  String get qrData {
    final type = security.toUpperCase().contains('WPA') ? 'WPA' : 'nopass';
    final pass = type == 'nopass' ? '' : password;
    return 'WIFI:T:$type;S:$ssid;P:$pass;;';
  }
}

class Plan {
  const Plan({
    required this.code,
    required this.name,
    required this.price,
    required this.dataMb,
    required this.minutes,
    required this.dataLabel,
    required this.validLabel,
  });

  final String code;
  final String name;
  final int price;
  final int dataMb;
  final int minutes;
  final String dataLabel;
  final String validLabel;

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
        code: (j['code'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        price: (j['price'] as num?)?.toInt() ?? 0,
        dataMb: (j['data_mb'] as num?)?.toInt() ?? 0,
        minutes: (j['minutes'] as num?)?.toInt() ?? 0,
        dataLabel: (j['data_label'] as String?) ?? '',
        validLabel: (j['valid_label'] as String?) ?? '',
      );
}

class WifiSession {
  const WifiSession({
    required this.id,
    required this.status,
    required this.planCode,
    required this.planName,
    required this.price,
    required this.dataMb,
    required this.mbUsed,
    required this.dataLeftMb,
    required this.percentUsed,
    required this.secondsLeft,
    required this.startedAt,
    required this.expiresAt,
    required this.phone,
    required this.receipt,
  });

  final String id;
  final String status;
  final String planCode;
  final String planName;
  final double price;
  final double dataMb;
  final double mbUsed;
  final double dataLeftMb;
  final int percentUsed;
  final int secondsLeft;
  final String startedAt;
  final String expiresAt;
  final String phone;
  final String receipt;

  bool get isActive => status == 'active';
  bool get isPending => status == 'pending';
  bool get isOver => !isActive && !isPending;

  factory WifiSession.fromJson(Map<String, dynamic> j) => WifiSession(
        id: (j['id'] as String?) ?? '',
        status: (j['status'] as String?) ?? 'unknown',
        planCode: (j['plan_code'] as String?) ?? '',
        planName: (j['plan'] as String?) ?? 'Pass',
        price: (j['price'] as num?)?.toDouble() ?? 0,
        dataMb: (j['data_mb'] as num?)?.toDouble() ?? 0,
        mbUsed: (j['mb_used'] as num?)?.toDouble() ?? 0,
        dataLeftMb: (j['data_left_mb'] as num?)?.toDouble() ?? 0,
        percentUsed: (j['percent_used'] as num?)?.toInt().clamp(0, 100) ?? 0,
        secondsLeft: (j['seconds_left'] as num?)?.toInt().clamp(0, 31536000) ?? 0,
        startedAt: (j['started_at'] as String?) ?? '',
        expiresAt: (j['expires_at'] as String?) ?? '',
        phone: (j['phone'] as String?) ?? '',
        receipt: (j['receipt'] as String?) ?? '',
      );
}

class UpdateStatus {
  const UpdateStatus({
    required this.current,
    this.latest,
    this.ready = false,
    this.checking = false,
    this.error,
    this.notes,
    this.canInstall = true,
  });

  final String current;
  final String? latest;
  final bool ready;
  final bool checking;
  final String? error;
  final String? notes;
  final bool canInstall;

  bool get hasUpdate => latest != null && _newer(latest!, current);

  /// "1.2.10" > "1.2.9"; ignores anything after a "+" or "-".
  static bool _newer(String a, String b) {
    final pa = a.split(RegExp(r'[+-]')).first.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final pb = b.split(RegExp(r'[+-]')).first.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final length = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < length; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  factory UpdateStatus.fromJson(Map<String, dynamic> j) => UpdateStatus(
        current: (j['current'] as String?) ?? '',
        latest: j['latest'] as String?,
        ready: (j['ready'] as bool?) ?? false,
        checking: (j['checking'] as bool?) ?? false,
        error: j['error'] as String?,
        notes: j['notes'] as String?,
        canInstall: (j['canInstall'] as bool?) ?? true,
      );
}
