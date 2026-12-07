import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/config.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/speed_test.dart';
import 'scope.dart';
import 'speed_page.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _url = TextEditingController();
  bool _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_seeded) {
      _seeded = true;
      _url.text = AppScope.read(context).portalUrl;
    }
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final u = s.update;

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
        children: [
          const _SectionLabel('CONNECTION'),
          SectionCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    s.connectedToWifi ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                    color: s.connectedToWifi ? kOk : kMuted,
                  ),
                  title: Text(s.wifiName,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  subtitle: Text(
                    s.connectedToWifi
                        ? (s.online ? 'Connected \u00b7 online' : 'Connected \u00b7 no active pass')
                        : 'Not connected',
                    style: const TextStyle(fontSize: 12.5, color: kMuted),
                  ),
                  trailing: StatusPill(
                    label: s.online ? 'Online' : (s.connectedToWifi ? 'Wi-Fi' : 'Off'),
                    color: s.online ? kOk : (s.connectedToWifi ? kWarn : kMuted),
                  ),
                ),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: const Text('Portal address',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700, color: kMuted)),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _url,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'http://192.168.137.1:8080',
                          filled: true,
                          fillColor: const Color(0xFFF9FAFB),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: kLine),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: kLine),
                          ),
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                        ),
                        style: const TextStyle(fontSize: 13.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 46,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(72, 46),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        onPressed: () async {
                          await s.setPortalUrl(_url.text);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Portal set to ${s.portalUrl}')),
                          );
                        },
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Guests use http://192.168.137.1:8080. Change this only if the hotspot runs elsewhere.',
                  style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.35),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 6),
                _DiagRow(
                  label: 'Wi-Fi',
                  value: s.connectedToWifi ? 'Connected' : 'Not connected',
                  color: s.connectedToWifi ? kOk : kMuted,
                ),
                _DiagRow(
                  label: 'Portal',
                  value: s.portalReachable ? 'Answering' : 'No answer',
                  color: s.portalReachable ? kOk : kWarn,
                ),
                _DiagRow(
                  label: 'Last sync',
                  value: s.lastRefresh == null ? 'Never' : formatAgo(s.lastRefresh),
                  color: s.lastRefresh == null
                      ? kMuted
                      : (s.syncStale ? kWarn : kOk),
                ),
                _DiagRow(
                  label: 'Background',
                  value: s.batteryOptimized ? 'Battery optimized' : 'Unrestricted',
                  color: s.batteryOptimized ? kWarn : kOk,
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: s.refresh,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Recheck connection'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.settings_input_antenna_rounded, color: kBrand),
                  title: const Text('Android Wi-Fi settings',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  subtitle: const Text(
                    'Join ANNAN-WiFi there to put every app online',
                    style: TextStyle(fontSize: 12, color: kMuted),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: kMuted),
                  onTap: s.openWifiSettings,
                ),
              ],
            ),
          ),
          const _SectionLabel('ALERTS'),
          SectionCard(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
            child: Column(
              children: [
                SwitchListTile(
                  value: s.watchEnabled,
                  onChanged: (v) => s.setWatchEnabled(v),
                  secondary: const Icon(Icons.notifications_active_outlined, color: kBrand),
                  title: const Text('Background monitoring',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  subtitle: const Text(
                    'Watches the hotspot and warns you when a pass is running low or has ended.',
                    style: TextStyle(fontSize: 12.5, color: kMuted),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.notifications_outlined, color: kBrand),
                  title: const Text('Notifications',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  subtitle: Text(
                    s.notificationsAllowed
                        ? 'Allowed \u00b7 join, low-data and expiry alerts'
                        : 'Not allowed yet',
                    style: const TextStyle(fontSize: 12.5, color: kMuted),
                  ),
                  trailing: s.notificationsAllowed
                      ? const StatusPill(label: 'Allowed', color: kOk)
                      : TextButton(
                          onPressed: s.requestNotifications,
                          child: const Text('Allow'),
                        ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.send_outlined, color: kBrand),
                  title: const Text('Send a test alert',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  subtitle: const Text('Checks the notification channel',
                      style: TextStyle(fontSize: 12.5, color: kMuted)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: kMuted),
                  onTap: s.notificationsAllowed ? s.sendTestNotification : s.requestNotifications,
                ),
              ],
            ),
          ),
          _BatteryCard(state: s),
          const _SectionLabel('SPEED'),
          SectionCard(
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 12),
            child: Column(
              children: [
                SwitchListTile(
                  value: s.autoSpeedTest,
                  onChanged: s.setAutoSpeedTest,
                  secondary: const Icon(Icons.speed_rounded, color: kBrand),
                  title: const Text('Automatic speed test',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  subtitle: const Text(
                    'One quick test (about 5 MB) every 6 hours while a pass is active.',
                    style: TextStyle(fontSize: 12.5, color: kMuted),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.history_rounded, color: kBrand),
                  title: const Text('Last test',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  subtitle: Text(
                    s.lastSpeed == null
                        ? 'Not tested yet'
                        : '${formatMbps(s.lastSpeed!.downloadMbps)} down \u00b7 '
                            '${formatMbps(s.lastSpeed!.uploadMbps)} up \u00b7 '
                            '${s.lastSpeed!.latencyMs} ms',
                    style: const TextStyle(fontSize: 12.5, color: kMuted),
                  ),
                  trailing: Text(
                    s.lastSpeed == null ? '' : formatAgo(s.lastSpeed!.at),
                    style: const TextStyle(fontSize: 11.5, color: kMuted),
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const SpeedTestPage()),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 54, right: 0),
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const SpeedTestPage()),
                    ),
                    icon: const Icon(Icons.speed_rounded),
                    label: const Text('Check internet speed'),
                  ),
                ),
              ],
            ),
          ),
          const _SectionLabel('UPDATES'),
          SectionCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.system_update_alt_rounded, color: kBrand),
                  title: const Text('Installed version',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  trailing: Text(
                    'v${s.appVersion}',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800, color: kInk),
                  ),
                ),
                Text(
                  _updateLine(u),
                  style: const TextStyle(fontSize: 12.5, color: kMuted, height: 1.4),
                ),
                if (u != null && u.hasUpdate) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5FAFF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFB2DDFF)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('What\u2019s new in ${u.latest}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w800, color: kInk)),
                        const SizedBox(height: 5),
                        Text(
                          (u.notes?.trim().isNotEmpty ?? false)
                              ? u.notes!
                              : 'Bug fixes and improvements.',
                          maxLines: 8,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: kMuted, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ],
                if (u?.canInstall == false) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Android is blocking installs from Annan Wi-Fi. Allow it once in the next screen.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF7A2E0E), height: 1.4),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: s.openInstallSettings,
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: const Text('Allow app installs'),
                  ),
                ],
                const SizedBox(height: 10),
                if (u?.ready == true) ...[
                  FilledButton.icon(
                    onPressed: () => _confirmInstall(context, s),
                    icon: const Icon(Icons.download_done_rounded),
                    label: Text('Install v${u?.latest}'),
                  ),
                  const SizedBox(height: 8),
                ] else if (u != null && u.hasUpdate) ...[
                  OutlinedButton.icon(
                    onPressed: null,
                    icon: const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    label: Text('Downloading v${u.latest}\u2026'),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  onPressed: u?.checking == true ? null : s.checkUpdate,
                  icon: u?.checking == true
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh_rounded),
                  label: const Text('Check for updates'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Updates download quietly on Wi-Fi, verify their size and SHA-256, and Android asks before installing. No Play Store needed.',
                  style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.4),
                ),
              ],
            ),
          ),
          const _SectionLabel('ABOUT'),
          SectionCard(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.code_rounded, color: kBrand),
                  title: const Text('Source code',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  subtitle: Text(Config.repo,
                      style: const TextStyle(fontSize: 12.5, color: kMuted)),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: kMuted),
                  onTap: () => s.openUrl(Config.repoUrl),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined, color: kBrand),
                  title: const Text('Latest release',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  subtitle: const Text('Download the APK for another phone',
                      style: TextStyle(fontSize: 12.5, color: kMuted)),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: kMuted),
                  onTap: () => s.openUrl(Config.releasesUrl),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.slideshow_rounded, color: kBrand),
                  title: const Text('Show the intro again',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: kMuted),
                  onTap: s.replayOnboarding,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.fingerprint_rounded, color: kBrand),
                  title: const Text('This device',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  subtitle: Text(
                    s.deviceId,
                    style: const TextStyle(fontSize: 11.5, color: kMuted),
                  ),
                  trailing: IconButton(
                    tooltip: 'Copy device id',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: s.deviceId));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Device id copied')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 17, color: kMuted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Annan Wi-Fi keeps your usage on the hotspot. The app stores only your portal address, alert preferences and last speed test on this phone.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.45),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmInstall(BuildContext context, AppState s) async {
    final u = s.update;
    if (u == null) return;
    final install = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Update to ${u.latest}?'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(
              (u.notes?.trim().isNotEmpty ?? false)
                  ? u.notes!
                  : 'Bug fixes and improvements.',
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.canInstallApk ? 'Install' : 'Allow installs'),
          ),
        ],
      ),
    );
    if (install != true) return;
    if (s.canInstallApk) {
      await s.installUpdate();
    } else {
      await s.openInstallSettings();
    }
  }

  String _updateLine(UpdateStatus? u) {
    if (u == null) return 'Checking GitHub for a newer build\u2026';
    if (u.checking) return 'Checking GitHub\u2026';
    final err = u.error;
    if (err != null && err.trim().isNotEmpty) return 'Could not check: $err';
    if (u.ready) return 'Version ${u.latest} downloaded \u2014 review the notes, then install.';
    if (u.hasUpdate) return 'Version ${u.latest} found. It downloads on Wi-Fi.';
    if (u.latest != null) return 'You are on the latest version.';
    return 'Automatic updates from GitHub releases.';
  }
}

class _BatteryCard extends StatelessWidget {
  const _BatteryCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final optimized = state.batteryOptimized;
    return SectionCard(
      color: optimized ? const Color(0xFFFFFCF5) : null,
      borderColor: optimized ? const Color(0xFFFEDF89) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                optimized ? Icons.battery_alert_rounded : Icons.battery_saver_rounded,
                color: optimized ? const Color(0xFFB54708) : kOk,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Keep alerts running',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: kInk),
                ),
              ),
              if (!optimized) const StatusPill(label: 'Unrestricted', color: kOk),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            optimized
                ? 'Android may pause Annan Wi-Fi in the background, so join, data and expiry alerts can be late. '
                    'Set the app to Unrestricted in battery settings.'
                : 'Android will keep the background monitor running. Alerts arrive without opening the app.',
            style: TextStyle(
              fontSize: 12.5,
              color: optimized ? const Color(0xFF7A2E0E) : kMuted,
              height: 1.45,
            ),
          ),
          if (optimized) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: state.requestIgnoreBattery,
              icon: const Icon(Icons.battery_charging_full_rounded, size: 18),
              label: const Text('Allow background'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: state.openAppSettings,
              child: const Text('Open app settings'),
            ),
          ],
        ],
      ),
    );
  }
}

class _DiagRow extends StatelessWidget {
  const _DiagRow({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: kMuted)),
          const Spacer(),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(value,
              style: TextStyle(fontSize: 12.5, color: color, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w800,
          color: kMuted,
        ),
      ),
    );
  }
}
