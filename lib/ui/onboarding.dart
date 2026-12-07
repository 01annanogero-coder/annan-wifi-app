import 'package:flutter/material.dart';

import 'theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pages = PageController();
  int _index = 0;

  static const _slides = [
    _Slide(
      icon: Icons.wifi_tethering_rounded,
      title: 'One tap to get online',
      body:
          'Join ANNAN-WiFi and the portal opens inside the app. No password typing, no browser, no hunting for the payment page.',
    ),
    _Slide(
      icon: Icons.data_usage_rounded,
      title: 'See what is left',
      body:
          'Live time and data left, straight from the hotspot. Turn on background alerts and you will know before your pass runs out.',
    ),
    _Slide(
      icon: Icons.qr_code_2_rounded,
      title: 'Share the Wi-Fi',
      body:
          'Show the QR code and a friend joins with their camera. The app also updates itself from GitHub, so you always have the latest.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_index == _slides.length - 1) {
      widget.onDone();
      return;
    }
    _pages.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _slides.length - 1;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: widget.onDone,
                child: const Text('Skip'),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => _SlideView(slide: _slides[i]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _slides.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _index ? kBrand : const Color(0xFFD0D5DD),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
              child: FilledButton(
                onPressed: _next,
                child: Text(last ? 'Get started' : 'Next'),
              ),
            ),
            const Text(
              'Annan Wi-Fi \u00b7 pay as you go',
              style: TextStyle(fontSize: 11.5, color: kMuted),
            ),
            const SizedBox(height: 14),
          ],
        ),
      ),
    );
  }
}

class _Slide {
  const _Slide({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 108,
            height: 108,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FD),
              borderRadius: BorderRadius.circular(32),
            ),
            child: Icon(slide.icon, size: 52, color: kBrand),
          ),
          const SizedBox(height: 30),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: kInk,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            slide.body,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14.5, color: kMuted, height: 1.5),
          ),
        ],
      ),
    );
  }
}
