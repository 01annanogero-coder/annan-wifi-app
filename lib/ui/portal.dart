import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/app_state.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

class PortalScreen extends StatefulWidget {
  const PortalScreen({super.key});

  @override
  State<PortalScreen> createState() => _PortalScreenState();
}

class _PortalScreenState extends State<PortalScreen> {
  WebViewController? _controller;
  AppState? _state;
  int _progress = 0;
  bool _failed = false;
  bool _loading = false;
  int _lastReload = -1;
  bool _created = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    _state = state;
    // The WebView is heavy on low-end phones: create it when Browse is opened,
    // not while the app is still painting Home.
    if (!_created) {
      if (state.tabIndex != 1) return;
      _created = true;
      _create(state);
      _lastReload = state.portalReloadToken;
      return;
    }
    if (_lastReload != state.portalReloadToken) {
      _lastReload = state.portalReloadToken;
      _load();
    }
  }

  void _create(AppState state) {
    late final WebViewController controller;
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(kBg)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageStarted: (url) {
            state.captureUrl(url);
            if (mounted) {
              setState(() {
                _loading = true;
                _failed = false;
              });
            }
          },
          onUrlChange: (change) {
            final url = change.url;
            if (url != null) state.captureUrl(url);
          },
          onPageFinished: (url) {
            state.captureUrl(url);
            if (!mounted) return;
            setState(() {
              _loading = false;
              _progress = 100;
            });
          },
          onWebResourceError: (error) {
            final mainFrame = error.isForMainFrame ?? true;
            if (mainFrame && error.errorCode != -3) {
              if (mounted) {
                setState(() {
                  _failed = true;
                  _loading = false;
                });
              }
            }
          },
          onNavigationRequest: (request) {
            final target = Uri.tryParse(request.url);
            final base = Uri.tryParse(state.portalUrl);
            if (target == null) return NavigationDecision.prevent;
            if (!request.isMainFrame) return NavigationDecision.navigate;
            if (base != null && target.host.isNotEmpty && target.host != base.host) {
              state.openUrl(request.url);
              return NavigationDecision.prevent;
            }
            if (target.scheme != 'http' && target.scheme != 'https') {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    _controller = controller;
    _loading = true;
    _loadWithDeviceCookie(controller, state);
  }

  /// The portal tags payments with the `annan_device` cookie, so the pass can
  /// follow this phone when Android gives it a new address. Setting it before
  /// the first load also covers the `/pay` request made by the page itself.
  Future<void> _loadWithDeviceCookie(
      WebViewController controller, AppState state) async {
    final host = Uri.tryParse(state.portalUrl)?.host ?? '';
    if (host.isNotEmpty && state.deviceId.isNotEmpty) {
      try {
        await WebViewCookieManager().setCookie(
          WebViewCookie(
            name: 'annan_device',
            value: state.deviceId,
            domain: host,
            path: '/',
          ),
        );
      } catch (_) {
        // Old WebView or a cookie manager that refuses the domain: the app's
        // X-Device header still covers the API side.
      }
    }
    await controller.loadRequest(Uri.parse(state.portalUrl), headers: const {
      'X-App': 'annan-wifi-android',
    });
  }

  void _load() {
    final c = _controller;
    final s = _state;
    if (c == null || s == null) return;
    setState(() {
      _failed = false;
      _loading = true;
      _progress = 0;
    });
    c.loadRequest(Uri.parse(s.portalUrl), headers: const {
      'X-App': 'annan-wifi-android',
    });
  }

  void _copyLink() {
    final s = _state;
    if (s == null) return;
    Clipboard.setData(ClipboardData(text: s.portalUrl));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Portal link copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final controller = _controller;

    return PopScope(
      canPop: state.tabIndex != 1,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final c = _controller;
        if (c != null && await c.canGoBack()) {
          await c.goBack();
          return;
        }
        state.goTab(0);
      },
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          titleSpacing: 4,
          title: const Text('Portal'),
          actions: [
            IconButton(
              tooltip: 'Reload',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'copy') _copyLink();
                if (value == 'wifi') state.openWifiSettings();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'copy', child: Text('Copy portal link')),
                PopupMenuItem(value: 'wifi', child: Text('Open Wi-Fi settings')),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            if (!state.connectedToWifi)
              Container(
                width: double.infinity,
                color: const Color(0xFFFFFAEB),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  children: [
                    const Icon(Icons.wifi_off_rounded, size: 16, color: Color(0xFFB54708)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Not on ${state.wifiName}. Tap Connect on Home to join.',
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF7A2E0E)),
                      ),
                    ),
                    TextButton(
                      onPressed: () => state.goTab(0),
                      child: const Text('Connect'),
                    ),
                  ],
                ),
              ),
            if (_loading)
              LinearProgressIndicator(
                value: _progress <= 0 ? null : _progress / 100,
                minHeight: 2.5,
                backgroundColor: const Color(0xFFEAF0F7),
                color: kBrand,
              ),
            Expanded(
              child: Stack(
                children: [
                  if (controller != null)
                    WebViewWidget(controller: controller)
                  else
                    const Center(child: CircularProgressIndicator()),
                  if (_failed && !_loading)
                    Container(
                      color: kBg,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(20),
                      child: SectionCard(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF2FD),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(Icons.wifi_off_rounded,
                                  color: kBrand, size: 26),
                            ),
                            const SizedBox(height: 14),
                            const Text('Portal not reachable',
                                style: TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w800, color: kInk)),
                            const SizedBox(height: 6),
                            Text(
                              'Join ${state.wifiName} first, then the payment page opens here.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 13, color: kMuted, height: 1.4),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: () {
                                state.connect();
                                _load();
                              },
                              icon: const Icon(Icons.wifi_rounded),
                              label: const Text('Connect & retry'),
                            ),
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry anyway'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
