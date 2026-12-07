import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/models.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

class ShareScreen extends StatefulWidget {
  const ShareScreen({super.key});

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  bool _wifiTab = true;
  bool _showPassword = false;

  void _copy(String text, String what) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$what copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final info = WifiInfo(
      ssid: s.wifiSsid,
      password: s.wifiPassword,
      security: 'WPA2',
      portalUrl: s.portalUrl,
    );
    final hasPassword = s.wifiPassword.isNotEmpty;
    final data = _wifiTab ? info.qrData : s.portalUrl;

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Share'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Wi-Fi'), icon: Icon(Icons.wifi_rounded)),
              ButtonSegment(
                  value: false, label: Text('Portal link'), icon: Icon(Icons.link_rounded)),
            ],
            selected: {_wifiTab},
            onSelectionChanged: (v) => setState(() => _wifiTab = v.first),
          ),
          const SizedBox(height: 14),
          SectionCard(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Column(
              children: [
                if (data.isEmpty || (_wifiTab && !hasPassword))
                  _MissingQr(
                    onConnect: () {
                      s.connect();
                    },
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: kLine),
                    ),
                    child: QrImageView(
                      data: data,
                      version: QrVersions.auto,
                      size: 226,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: kInk,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: kInk,
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                Text(
                  _wifiTab
                      ? 'Scan with a phone camera to join ${s.wifiName}'
                      : 'Scan to open the payment page',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13.5, color: kInk, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  _wifiTab
                      ? 'The code contains the network name and password, exactly like the sign at the shop.'
                      : 'Guests still need to be on ${s.wifiName} for this link to work.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: kMuted, height: 1.4),
                ),
              ],
            ),
          ),
          if (_wifiTab)
            SectionCard(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              child: Column(
                children: [
                  _CredRow(
                    label: 'Network',
                    value: s.wifiName,
                    icon: Icons.wifi_rounded,
                    onCopy: () => _copy(s.wifiName, 'Network name'),
                  ),
                  const Divider(height: 1),
                  _CredRow(
                    label: 'Password',
                    value: hasPassword
                        ? (_showPassword ? s.wifiPassword : '\u2022' * 12)
                        : 'Not known yet',
                    icon: Icons.key_rounded,
                    onCopy: hasPassword ? () => _copy(s.wifiPassword, 'Password') : null,
                    trailing: hasPassword
                        ? IconButton(
                            tooltip: _showPassword ? 'Hide' : 'Show',
                            onPressed: () => setState(() => _showPassword = !_showPassword),
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 20,
                              color: kMuted,
                            ),
                          )
                        : null,
                  ),
                  const Divider(height: 1),
                  _CredRow(
                    label: 'Portal',
                    value: s.portalUrl,
                    icon: Icons.public_rounded,
                    onCopy: () => _copy(s.portalUrl, 'Portal link'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          FilledButton.icon(
            onPressed: () {
              if (_wifiTab && hasPassword) {
                s.shareWifi();
              } else if (!_wifiTab) {
                s.sharePortal();
              } else {
                _copy(s.portalUrl, 'Portal link');
              }
            },
            icon: const Icon(Icons.ios_share_rounded),
            label: Text(_wifiTab ? 'Share the invite' : 'Share the link'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => setState(() => _wifiTab = !_wifiTab),
            icon: Icon(_wifiTab ? Icons.link_rounded : Icons.wifi_rounded),
            label: Text(_wifiTab ? 'Show the portal QR instead' : 'Show the Wi-Fi QR instead'),
          ),
          const SizedBox(height: 18),
          const Text(
            'Anyone who joins with this password can reach the portal, but still has to buy a pass to browse.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _MissingQr extends StatelessWidget {
  const _MissingQr({required this.onConnect});

  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 254,
      height: 254,
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kLine),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.qr_code_2_rounded, size: 54, color: kMuted),
          const SizedBox(height: 10),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'The Wi-Fi password is fetched from the hotspot the first time you connect.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: kMuted, height: 1.4),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(onPressed: onConnect, child: const Text('Connect now')),
        ],
      ),
    );
  }
}

class _CredRow extends StatelessWidget {
  const _CredRow({
    required this.label,
    required this.value,
    required this.icon,
    this.onCopy,
    this.trailing,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onCopy;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, size: 18, color: kBrand),
          const SizedBox(width: 10),
          SizedBox(
            width: 74,
            child: Text(label,
                style: const TextStyle(fontSize: 12.5, color: kMuted, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, color: kInk, fontWeight: FontWeight.w600),
            ),
          ),
          ?trailing,
          IconButton(
            tooltip: 'Copy',
            onPressed: onCopy,
            icon: const Icon(Icons.copy_rounded, size: 18, color: kMuted),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
