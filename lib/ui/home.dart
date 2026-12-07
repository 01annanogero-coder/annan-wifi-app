import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/speed_test.dart';
import 'scope.dart';
import 'speed_page.dart';
import 'theme.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final statusLabel = s.online
        ? 'Online'
        : s.connectedToWifi
            ? 'Wi-Fi'
            : 'Offline';
    final statusColor = s.online
        ? const Color(0xFF7BF1B5)
        : s.connectedToWifi
            ? const Color(0xFFFFD48A)
            : const Color(0xFFFFB4AB);

    return Column(
      children: [
        BrandHeader(
          subtitle: s.online
              ? 'You are online. Live usage below updates every few seconds.'
              : s.connectedToWifi
                  ? 'Connected to ${s.wifiName}. A pass starts your internet.'
                  : 'Fast 5G internet. Pay only for what you use.',
          status: statusLabel,
          statusColor: statusColor,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: s.refresh,
            color: kBrand,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                if (s.notice != null)
                  NoticeBanner(text: s.notice!, onClose: s.clearNotice),
                if (s.connectedToWifi && !s.portalReachable && s.session != null)
                  _StaleBanner(state: s),
                if (!s.connectedToWifi)
                  _ConnectCard(state: s)
                else if (!s.firstSyncDone)
                  const _CheckingCard()
                else if (!s.portalReachable && s.session == null)
                  _NoPortalCard(state: s)
                else
                  _SessionSection(state: s),
                _SpeedCard(state: s),
                _StatsRow(state: s),
                _ActionsCard(state: s),
                if (s.update?.hasUpdate == true) _UpdateCard(state: s),
                const SizedBox(height: 4),
                Text(
                  s.lastRefresh == null
                      ? 'Live figures come from the hotspot.'
                      : 'Time and data come from the hotspot every 5 seconds.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, color: kMuted),
                ),
                const SizedBox(height: 4),
                Text(
                  s.portalUrl,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, color: kMuted),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _IssueText {
  const _IssueText(this.title, this.body, {this.showAppInfo = false});

  final String title;
  final String body;
  final bool showAppInfo;
}

_IssueText? _issueFor(String? reason) => switch (reason) {
      'cancelled' => const _IssueText(
          'Join cancelled',
          'Android asked you to confirm ANNAN-WiFi. Tap Connect again, then choose Connect on the system dialog.',
        ),
      'timeout' => const _IssueText(
          'Hotspot not found',
          'ANNAN-WiFi was not in range, or the laptop\u2019s Mobile Hotspot is off. '
              'Move closer to the laptop, check that the hotspot is on, then try again.',
        ),
      'permission' => const _IssueText(
          'Android blocked the join',
          'Annan Wi-Fi needs nearby Wi-Fi access. Allow it in the app settings, or join the network from Android Wi-Fi settings.',
          showAppInfo: true,
        ),
      'lost' => const _IssueText(
          'Connection dropped',
          'You moved out of range, or the hotspot restarted. Tap Connect when you are back in range.',
        ),
      'failed' => const _IssueText(
          'Could not join ANNAN-WiFi',
          'Check that the hotspot is on and that the password has not changed, then try again.',
          showAppInfo: true,
        ),
      _ => null,
    };

class _ConnectCard extends StatelessWidget {
  const _ConnectCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final issue = _issueFor(state.connectErrorReason);
    final title = issue?.title ?? 'One tap to get online';
    final body = issue?.body ??
        'Join ${state.wifiName}. The portal opens by itself \u2014 no typing the password, no browser.';

    return SectionCard(
      color: issue == null ? null : const Color(0xFFFFFCF5),
      borderColor: issue == null ? null : const Color(0xFFFEDF89),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: issue == null ? const Color(0xFFEAF2FD) : const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  issue == null ? Icons.wifi_find_rounded : Icons.wifi_off_rounded,
                  color: issue == null ? kBrand : const Color(0xFFB54708),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800, color: kInk)),
                    const SizedBox(height: 3),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 13,
                        color: issue == null ? kMuted : const Color(0xFF7A2E0E),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (issue != null && state.connectErrorAt != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.history_rounded, size: 13, color: kMuted),
                const SizedBox(width: 5),
                Text('Last attempt ${formatAgo(state.connectErrorAt)}',
                    style: const TextStyle(fontSize: 11.5, color: kMuted)),
              ],
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: state.connecting ? null : state.connect,
            icon: state.connecting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                  )
                : const Icon(Icons.wifi_rounded),
            label: Text(
              state.connecting
                  ? 'Connecting\u2026'
                  : (issue == null ? 'Connect & open portal' : 'Try again'),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton(
              onPressed: state.openWifiSettings,
              child: const Text('Use Android Wi-Fi settings instead'),
            ),
          ),
          if (issue?.showAppInfo == true)
            Center(
              child: TextButton(
                onPressed: state.openAppSettings,
                child: const Text('Open app settings'),
              ),
            ),
          const Text(
            'Android asks you to confirm the network \u2014 its own security rule, not a password.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _CheckingCard extends StatelessWidget {
  const _CheckingCard();

  @override
  Widget build(BuildContext context) {
    return const SectionCard(
      child: Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: kBrand),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'Checking your pass on the hotspot\u2026',
              style: TextStyle(fontSize: 14, color: kInk, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _StaleBanner extends StatelessWidget {
  const _StaleBanner({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      color: const Color(0xFFFFFAEB),
      borderColor: const Color(0xFFFEDF89),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded, size: 18, color: Color(0xFFB54708)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hotspot isn\u2019t answering',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13.5, color: kInk),
                ),
                Text(
                  'Showing the last figures, synced ${formatAgo(state.lastRefresh)}. '
                  'The laptop may be asleep or the portal may be restarting.',
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF7A2E0E), height: 1.4),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: state.refreshing ? null : state.refresh,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _NoPortalCard extends StatelessWidget {
  const _NoPortalCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      borderColor: const Color(0xFFFEDF89),
      color: const Color(0xFFFFFCF5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.router_outlined, color: Color(0xFFB54708)),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Hotspot isn\u2019t answering',
                    style: TextStyle(fontWeight: FontWeight.w800, color: kInk)),
              ),
              const StatusPill(label: 'Portal down', color: kWarn),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'You are on ${state.wifiName}, so you are in range, but ${state.portalUrl} did not respond. '
            'The laptop may be asleep or the portal may be restarting.',
            style: const TextStyle(fontSize: 13, color: Color(0xFF7A2E0E), height: 1.4),
          ),
          if (state.lastRefresh != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.history_rounded, size: 13, color: kMuted),
                const SizedBox(width: 5),
                Text('Last successful sync ${formatAgo(state.lastRefresh)}',
                    style: const TextStyle(fontSize: 11.5, color: kMuted)),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: state.refreshing ? null : state.refresh,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Test again'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: state.openWifiSettings,
                  child: const Text('Wi-Fi settings'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SessionSection extends StatelessWidget {
  const _SessionSection({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state.session;
    if (s == null) return _NoPassCard(state: state);
    if (s.isPending) return _PendingCard(state: state, session: s);
    if (s.isActive && state.secondsLeft > 0) return _OnlineCard(state: state, session: s);
    return _NoPassCard(state: state, lastSession: s);
  }
}

class _OnlineCard extends StatelessWidget {
  const _OnlineCard({required this.state, required this.session});

  final AppState state;
  final WifiSession session;

  @override
  Widget build(BuildContext context) {
    final percent = session.percentUsed;
    final tint = percent >= 95
        ? kBad
        : percent >= 80
            ? kWarn
            : kBrand;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const StatusPill(label: 'ONLINE', color: kOk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  session.planName,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: kInk),
                ),
              ),
              Text('KES ${session.price.toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 13, color: kMuted, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TIME LEFT',
                        style: TextStyle(
                            fontSize: 11,
                            color: kMuted,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6)),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatLeft(state.secondsLeft),
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: kInk,
                          letterSpacing: -1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('expires ${session.expiresAt}',
                        style: const TextStyle(fontSize: 11.5, color: kMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 86,
                height: 86,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: percent / 100,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        backgroundColor: const Color(0xFFEAF0F7),
                        valueColor: AlwaysStoppedAnimation<Color>(tint),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$percent%',
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w800, color: kInk)),
                        const Text('used',
                            style: TextStyle(fontSize: 10.5, color: kMuted)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          DataMeter(
            usedMb: session.mbUsed,
            totalMb: session.dataMb,
            percent: percent,
            color: tint,
          ),
          if (session.receipt.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.receipt_long_outlined, size: 15, color: kMuted),
                const SizedBox(width: 6),
                Text('Receipt ${session.receipt}',
                    style: const TextStyle(fontSize: 12, color: kMuted)),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: state.syncStale ? kWarn : kOk,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                state.syncStale
                    ? 'Last synced ${formatAgo(state.lastRefresh)}'
                    : 'Synced ${formatAgo(state.lastRefresh)}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: state.syncStale ? kWarn : kMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (state.refreshing)
                const SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(strokeWidth: 1.6))
              else
                InkWell(
                  onTap: state.refresh,
                  borderRadius: BorderRadius.circular(999),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.refresh_rounded, size: 16, color: kMuted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => state.goTab(1),
            icon: const Icon(Icons.public_rounded),
            label: const Text('Browse the web'),
          ),
        ],
      ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.state, required this.session});

  final AppState state;
  final WifiSession session;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      borderColor: const Color(0xFFB2DDFF),
      color: const Color(0xFFF5FAFF),
      child: Column(
        children: [
          const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(strokeWidth: 3, color: kBrand),
          ),
          const SizedBox(height: 12),
          const Text('Check your phone',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: kInk)),
          const SizedBox(height: 4),
          Text(
            'A payment request for ${session.planName} (KES ${session.price.toStringAsFixed(0)}) was sent to ${session.phone}. Enter your M-Pesa PIN to get online.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: kMuted, height: 1.4),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => state.goTab(1),
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Open the payment page'),
          ),
        ],
      ),
    );
  }
}

class _NoPassCard extends StatelessWidget {
  const _NoPassCard({required this.state, this.lastSession});

  final AppState state;
  final WifiSession? lastSession;

  @override
  Widget build(BuildContext context) {
    final ended = lastSession != null;
    final ranOutOfData =
        ended && (lastSession!.mbUsed >= lastSession!.dataMb || lastSession!.dataMb <= 0);
    return SectionCard(
      color: ended ? const Color(0xFFFFFBFA) : null,
      borderColor: ended ? const Color(0xFFFECDCA) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  ended ? Icons.timer_off_rounded : Icons.local_fire_department_rounded,
                  color: const Color(0xFFB54708),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ended ? 'Your pass ended' : 'You are on the Wi-Fi',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800, color: kInk)),
                    const SizedBox(height: 3),
                    Text(
                      ended
                          ? (ranOutOfData
                              ? 'You used all the data on your last pass. Buy another to get back online.'
                              : 'Your time ran out. Buy another pass to get back online.')
                          : 'Buy a pass to start browsing. Data and time start when M-Pesa confirms.',
                      style: const TextStyle(fontSize: 13, color: kMuted, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (ended) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECDCA)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text('Last pass',
                          style: TextStyle(fontSize: 12.5, color: kMuted)),
                      const Spacer(),
                      Text(
                        '${lastSession!.planName} \u00b7 used ${formatData(lastSession!.mbUsed)}',
                        style: const TextStyle(
                            fontSize: 12.5, color: kInk, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  if (lastSession!.expiresAt.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Text('Ended',
                            style: TextStyle(fontSize: 12.5, color: kMuted)),
                        const Spacer(),
                        Text(lastSession!.expiresAt,
                            style: const TextStyle(fontSize: 12.5, color: kMuted)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => state.goTab(1),
            icon: const Icon(Icons.shopping_bag_outlined),
            label: Text(ended ? 'Buy another pass' : 'Buy a Wi-Fi pass'),
          ),
          const SizedBox(height: 6),
          const Center(
            child: Text(
              'Passes start at KES 10 \u00b7 pay with M-Pesa',
              style: TextStyle(fontSize: 11.5, color: kMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedCard extends StatelessWidget {
  const _SpeedCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final speed = state.speed;
    final last = state.lastSpeed;
    final running = speed.running;
    void openSpeed() => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SpeedTestPage()),
        );

    return InkWell(
      onTap: openSpeed,
      borderRadius: BorderRadius.circular(18),
      child: SectionCard(
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FD),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.speed_rounded, color: kBrand, size: 22),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Internet speed',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800, color: kInk)),
                    const SizedBox(height: 2),
                    Text(
                      running
                          ? 'Testing now\u2026'
                          : last != null
                              ? 'Last tested ${formatAgo(last.at)}'
                              : 'Not tested yet',
                      style: const TextStyle(fontSize: 12, color: kMuted),
                    ),
                  ],
                ),
              ),
              if (running)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: kBrand),
                )
              else if (last != null)
                StatusPill(label: '${formatMbps(last.downloadMbps)} Mbps', color: kOk),
            ],
          ),
          if (running) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text('${formatMbps(speed.liveMbps)} Mbps',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800, color: kBrand)),
                const SizedBox(width: 6),
                const Text('live', style: TextStyle(fontSize: 12, color: kMuted)),
                const Spacer(),
                TextButton(onPressed: state.stopSpeedTest, child: const Text('Stop')),
              ],
            ),
          ] else if (last != null) ...[
            const SizedBox(height: 8),
            Text(
              '${formatMbps(last.downloadMbps)} down \u00b7 '
              '${formatMbps(last.uploadMbps)} up \u00b7 ${last.latencyMs} ms',
              style: const TextStyle(fontSize: 12.5, color: kMuted),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SpeedTestPage()),
            ),
            icon: Icon(running ? Icons.open_in_new_rounded : Icons.speed_rounded),
            label: Text(
              running
                  ? 'View live test'
                  : (last != null ? 'Check speed again' : 'Check internet speed'),
            ),
          ),
        ],
      ),
    ),
  );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state.session;
    final timeLeft = s == null || !s.isActive ? '\u2013' : formatLeft(state.secondsLeft);
    final dataLeft = s == null ? '\u2013' : formatData(s.dataLeftMb);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: MetricTile(
              icon: Icons.timer_outlined,
              value: timeLeft,
              label: 'Time left',
              tint: kBrand,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MetricTile(
              icon: Icons.data_usage_rounded,
              value: dataLeft,
              label: 'Data left',
              tint: kOk,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MetricTile(
              icon: Icons.wifi_tethering_rounded,
              value: state.connectedToWifi ? 'On' : 'Off',
              label: 'Wi-Fi',
              tint: state.connectedToWifi ? kOk : kMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionsCard extends StatelessWidget {
  const _ActionsCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.qr_code_2_rounded, color: kBrand),
            title: const Text('Share the Wi-Fi',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            subtitle: const Text('QR code with the network and password'),
            trailing: const Icon(Icons.chevron_right_rounded, color: kMuted),
            onTap: () => state.goTab(2),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          SwitchListTile(
            value: state.watchEnabled,
            onChanged: (v) => state.setWatchEnabled(v),
            secondary: const Icon(Icons.notifications_active_outlined, color: kBrand),
            title: const Text('Background alerts',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            subtitle: Text(
              state.notificationsAllowed
                  ? 'Join, low-data and expiry alerts'
                  : 'Tap to allow notifications, then keep alerting',
              style: const TextStyle(fontSize: 12.5, color: kMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpdateCard extends StatelessWidget {
  const _UpdateCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final u = state.update!;
    return SectionCard(
      color: const Color(0xFFF5FAFF),
      borderColor: const Color(0xFFB2DDFF),
      child: Row(
        children: [
          const Icon(Icons.system_update_alt_rounded, color: kBrand),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Version ${u.latest} is available',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: kInk)),
                const SizedBox(height: 2),
                Text(u.ready ? 'Downloaded and ready to install.' : 'Downloading in the background.',
                    style: const TextStyle(fontSize: 12.5, color: kMuted)),
              ],
            ),
          ),
          TextButton(onPressed: () => state.goTab(3), child: const Text('Open')),
        ],
      ),
    );
  }
}
