import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/models.dart';
import 'scope.dart';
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
                  child: Text('Portal address',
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
                const SizedBox(height: 4),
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
                  _updateLine(s.update),
                  style: const TextStyle(fontSize: 12.5, color: kMuted, height: 1.4),
                ),
                const SizedBox(height: 12),
                if (s.update?.ready == true) ...[
                  FilledButton.icon(
                    onPressed: s.installUpdate,
                    icon: const Icon(Icons.download_done_rounded),
                    label: Text('Install v${s.update?.latest}'),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  onPressed: s.update?.checking == true ? null : s.checkUpdate,
                  icon: s.update?.checking == true
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh_rounded),
                  label: const Text('Check for updates'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Updates download quietly on Wi-Fi and Android asks before installing. No Play Store needed.',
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
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Annan Wi-Fi keeps your usage on the hotspot. The app stores only your portal address and alert preferences on this phone.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.45),
          ),
        ],
      ),
    );
  }

  String _updateLine(UpdateStatus? u) {
    if (u == null) return 'Checking GitHub for a newer build\u2026';
    if (u.checking) return 'Checking GitHub\u2026';
    final err = u.error;
    if (err != null && err.trim().isNotEmpty) return 'Could not check: $err';
    if (u.ready) return 'Version ${u.latest} downloaded \u2014 ready to install.';
    if (u.hasUpdate) return 'Version ${u.latest} found. It downloads on Wi-Fi.';
    if (u.latest != null) return 'You are on the latest version.';
    return 'Automatic updates from GitHub releases.';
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
