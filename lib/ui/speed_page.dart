import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/speed_test.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

class SpeedTestPage extends StatelessWidget {
  const SpeedTestPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final speed = state.speed;

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Internet speed'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          SectionCard(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
            child: Column(
              children: [
                SpeedGauge(
                  mbps: speed.gaugeValue,
                  running: speed.running,
                  phaseLabel: speed.phaseLabel,
                ),
                const SizedBox(height: 10),
                const Divider(height: 1),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _Reading(
                        label: 'Download',
                        value: speed.downloadMbps == null
                            ? '\u2013'
                            : '${formatMbps(speed.downloadMbps!)} Mbps',
                        icon: Icons.download_rounded,
                        color: kBrand,
                      ),
                    ),
                    Container(width: 1, height: 40, color: kLine),
                    Expanded(
                      child: _Reading(
                        label: 'Upload',
                        value: speed.uploadMbps == null
                            ? '\u2013'
                            : '${formatMbps(speed.uploadMbps!)} Mbps',
                        icon: Icons.upload_rounded,
                        color: kOk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Chip(
                      icon: Icons.speed_rounded,
                      text: speed.latencyMs == null ? 'Latency \u2013' : 'Latency ${speed.latencyMs} ms',
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      icon: Icons.data_usage_rounded,
                      text: speed.bytesUsed == 0
                          ? 'No data used'
                          : 'Used ${formatData(speed.bytesUsed / 1048576)}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (state.session?.isActive != true)
            SectionCard(
              borderColor: const Color(0xFFFEDF89),
              color: const Color(0xFFFFFCF5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFFB54708)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'A speed test needs an active pass',
                          style: TextStyle(fontWeight: FontWeight.w700, color: kInk),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Only the portal is reachable until a pass is active. Buy one, then come back and test.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF7A2E0E), height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      state.goTab(1);
                    },
                    icon: const Icon(Icons.shopping_bag_outlined),
                    label: const Text('Buy a pass'),
                  ),
                ],
              ),
            ),
          SectionCard(
            padding: const EdgeInsets.all(12),
            child: speed.running
                ? FilledButton.icon(
                    onPressed: state.stopSpeedTest,
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('Stop test'),
                    style: FilledButton.styleFrom(backgroundColor: kBad),
                  )
                : FilledButton.icon(
                    onPressed: state.session?.isActive == true
                        ? () => speed.run()
                        : () => state.runSpeedTest(),
                    icon: const Icon(Icons.speed_rounded),
                    label: Text(speed.hasDownload || speed.lastResult != null
                        ? 'Test again'
                        : 'Check internet speed'),
                  ),
          ),
          _InfoCard(state: state, speed: speed),
        ],
      ),
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontSize: 11.5, color: kMuted)),
          ],
        ),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: kInk)),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6F8),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: kMuted),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(fontSize: 11.5, color: kMuted)),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.state, required this.speed});

  final AppState state;
  final SpeedTestController speed;

  @override
  Widget build(BuildContext context) {
    final last = state.lastSpeed;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('How this works',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: kInk)),
          const SizedBox(height: 6),
          const Text(
            'The test downloads and uploads from Cloudflare, the same service speed.cloudflare.com uses. '
            'A full test moves about 12 MB of your pass; the automatic test moves about 5 MB at most every 6 hours.',
            style: TextStyle(fontSize: 12.5, color: kMuted, height: 1.45),
          ),
          if (last != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.history_rounded, size: 14, color: kMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Last test ${formatAgo(last.at)}'
                    '${last.automatic ? ' (automatic)' : ''} \u00b7 '
                    '${formatMbps(last.downloadMbps)} down / ${formatMbps(last.uploadMbps)} up',
                    style: const TextStyle(fontSize: 11.5, color: kMuted),
                  ),
                ),
              ],
            ),
          ],
          if (speed.error != null) ...[
            const SizedBox(height: 8),
            Text(speed.error!,
                style: const TextStyle(fontSize: 12, color: kBad, height: 1.4)),
          ],
        ],
      ),
    );
  }
}

/// Dial with the 0 / 1 / 5 / 10 / 20 / 50 / 100+ scale.
class SpeedGauge extends StatelessWidget {
  const SpeedGauge({
    super.key,
    required this.mbps,
    required this.running,
    required this.phaseLabel,
  });

  final double mbps;
  final bool running;
  final String phaseLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      height: 258,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: speedGaugeFraction(mbps)),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
            builder: (context, fraction, child) => CustomPaint(
              size: const Size(300, 258),
              painter: _GaugePainter(fraction),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatMbps(mbps),
                style: const TextStyle(
                  fontSize: 46,
                  fontWeight: FontWeight.w800,
                  color: kInk,
                  letterSpacing: -1.5,
                ),
              ),
              const Text('Megabits per second',
                  style: TextStyle(fontSize: 11.5, color: kMuted)),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (running)
                    const Padding(
                      padding: EdgeInsets.only(right: 6),
                      child: SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 1.8, color: kBrand),
                      ),
                    ),
                  Text(
                    phaseLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: running ? kBrand : (phaseLabel == 'Test complete' ? kOk : kMuted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.fraction);

  final double fraction;

  static const double _start = 150 * math.pi / 180;
  static const double _sweep = 240 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 8);
    const radius = 96.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final background = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFEDF0F4);
    canvas.drawArc(rect, _start, _sweep, false, background);

    if (fraction > 0.001) {
      final foreground = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..color = kBrand;
      canvas.drawArc(rect, _start, _sweep * fraction.clamp(0.0, 1.0), false, foreground);

      final angle = _start + _sweep * fraction.clamp(0.0, 1.0);
      final knob = center +
          Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      canvas.drawCircle(knob, 10, Paint()..color = Colors.white);
      canvas.drawCircle(
        knob,
        10,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = kBrand,
      );
    }

    for (var i = 0; i < speedStops.length; i++) {
      final angle = _start + _sweep * i / (speedStops.length - 1);
      final label = speedStops[i].toInt() == 100 ? '100+' : speedStops[i].toInt().toString();
      final pos = center +
          Offset(math.cos(angle) * (radius + 26), math.sin(angle) * (radius + 26));
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: kMuted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, pos - Offset(painter.width / 2, painter.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.fraction != fraction;
}
