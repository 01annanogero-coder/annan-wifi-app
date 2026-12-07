import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/models.dart';
import 'scope.dart';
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
                if (!s.connectedToWifi)
                  _ConnectCard(state: s)
                else if (s.lastRefresh == null)
                  const _CheckingCard()
                else if (!s.portalReachable && s.session == null)
                  _NoPortalCard(state: s)
                else
                  _SessionSection(state: s),
                _StatsRow(state: s),
                _ActionsCard(state: s),
                if (s.update?.hasUpdate == true) _UpdateCard(state: s),
                const SizedBox(height: 4),
                Text(
                  s.lastRefresh == null
                      ? 'Live figures come from the hotspot.'
                      : 'Live figures from the hotspot \u00b7 updated ${formatAgo(s.lastRefresh)}.',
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

class _ConnectCard extends StatelessWidget {
  const _ConnectCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FD),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.wifi_find_rounded, color: kBrand, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('One tap to get online',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: kInk)),
                    const SizedBox(height: 3),
                    Text(
                      'Join ${state.wifiName}. The portal opens by itself \u2014 no typing the password, no browser.',
                      style: const TextStyle(fontSize: 13, color: kMuted, height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
            label: Text(state.connecting ? 'Connecting\u2026' : 'Connect & open portal'),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: state.openWifiSettings,
              child: const Text('Use Android Wi-Fi settings instead'),
            ),
          ),
          const Text(
            'Android shows its own confirmation the first time. After that the phone remembers the network.',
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
                child: Text('The portal is not answering',
                    style: TextStyle(fontWeight: FontWeight.w800, color: kInk)),
              ),
              StatusPill(label: 'No signal', color: kWarn),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'You are on ${state.wifiName}, but ${state.portalUrl} did not respond. The hotspot laptop may be restarting.',
            style: const TextStyle(fontSize: 13, color: Color(0xFF7A2E0E), height: 1.4),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: state.refreshing ? null : state.refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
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
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.receipt_long_outlined, size: 15, color: kMuted),
                const SizedBox(width: 6),
                Text('Receipt ${session.receipt}',
                    style: const TextStyle(fontSize: 12, color: kMuted)),
                const Spacer(),
                if (state.refreshing)
                  const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(strokeWidth: 1.6)),
              ],
            ),
          ],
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
    return SectionCard(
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
                child: const Icon(Icons.local_fire_department_rounded,
                    color: Color(0xFFB54708), size: 24),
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
                          ? 'Buy another pass to get back online.'
                          : 'Buy a pass to start browsing. Data and time start when M-Pesa confirms.',
                      style: const TextStyle(fontSize: 13, color: kMuted, height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (ended) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('Last pass', style: TextStyle(fontSize: 12.5, color: kMuted)),
                const Spacer(),
                Text('${lastSession!.planName} \u00b7 used ${formatData(lastSession!.mbUsed)}',
                    style: const TextStyle(
                        fontSize: 12.5, color: kInk, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => state.goTab(1),
            icon: const Icon(Icons.shopping_bag_outlined),
            label: const Text('Buy a Wi-Fi pass'),
          ),
        ],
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
