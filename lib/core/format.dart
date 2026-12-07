String formatData(num mb) {
  if (mb >= 1024) {
    final gb = mb / 1024;
    return gb >= 10 ? '${gb.toStringAsFixed(0)} GB' : '${gb.toStringAsFixed(1)} GB';
  }
  return '${mb.round()} MB';
}

/// Compact countdown: "3d 4h", "2h 14m", "9m 40s".
String formatLeft(int seconds) {
  if (seconds <= 0) return '0m';
  final days = seconds ~/ 86400;
  final hours = (seconds % 86400) ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final secs = seconds % 60;
  if (days > 0) return '${days}d ${hours}h';
  if (hours > 0) return '${hours}h ${minutes}m';
  if (minutes > 0) return '${minutes}m ${secs}s';
  return '${secs}s';
}

/// "just now", "2 min ago" for the last successful refresh.
String formatAgo(DateTime? at) {
  if (at == null) return 'never';
  final secs = DateTime.now().difference(at).inSeconds;
  if (secs < 10) return 'just now';
  if (secs < 60) return '${secs}s ago';
  if (secs < 3600) return '${secs ~/ 60}m ago';
  return '${secs ~/ 3600}h ago';
}
