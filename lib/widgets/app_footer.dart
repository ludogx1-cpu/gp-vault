
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../src/theme_provider.dart';
import 'package:gp_faucet/src/brand_colors.dart';

class AppFooter extends StatelessWidget {
  const AppFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20.0, 18.0, 20.0, 12.0),
      decoration: BoxDecoration(
        color: gpChromeColor(context),
        border: Border(top: BorderSide(color: kGold.shade200, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6.0),
                child: Text(
                  "GOLDEN PAW",
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                    color: gpChromeGold(context),
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 20),

          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://goldenpaw.dog/studios'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: Text(
                  "Golden Paw Studios",
                  style: TextStyle(
                    color: gpChromeGold(context),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://goldenpaw.dog/dog-care/'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: Text(
                  "Dog Care Guide",
                  style: TextStyle(
                    color: gpChromeText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://goldenpaw.dog/shop/'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: Text(
                  "Shop",
                  style: TextStyle(
                    color: gpChromeText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.go('/blog'),
                child: Text(
                  "Blog",
                  style: TextStyle(
                    color: gpChromeText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://goldenpaw.dog/terms/'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: Text(
                  "Terms of Service",
                  style: TextStyle(
                    color: gpChromeText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://goldenpaw.dog/privacy/'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: Text(
                  "Privacy Policy",
                  style: TextStyle(
                    color: gpChromeText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.go('/cookies'),
                child: Text(
                  "Cookie Policy",
                  style: TextStyle(
                    color: gpChromeText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.go('/faq'),
                child: Text(
                  "FAQ",
                  style: TextStyle(
                    color: gpChromeText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.go('/contact'),
                child: Text(
                  "Contact / Help Desk",
                  style: TextStyle(
                    color: gpChromeText(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  launchUrl(
                    Uri.parse(
                      'https://www.trustpilot.com/review/goldenpaw.dog',
                    ),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: const Text(
                  "Trustpilot Reviews",
                  style: TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://www.patreon.com/c/goldenpawstudios'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: const Text(
                  "Support us on Patreon",
                  style: TextStyle(
                    color: Color(0xFFFF424D),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              IconButton(
                icon: Text(
                  '𝕏',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: gpChromeText(context),
                  ),
                ),
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://x.com/ludogx101'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                tooltip: 'Follow us on X (@ludogx101)',
              ),
              IconButton(
                icon: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    gradient: const RadialGradient(
                      center: Alignment(-0.8, 0.8),
                      radius: 1.2,
                      colors: [
                        Color(0xFFFFDC80),
                        Color(0xFFF77737),
                        Color(0xFFF56040),
                        Color(0xFFFD1D1D),
                        Color(0xFFE1306C),
                        Color(0xFFC13584),
                        Color(0xFF833AB4),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Center(
                    child: Icon(Icons.camera_alt, size: 15, color: Colors.white),
                  ),
                ),
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://www.instagram.com/goldenpawdoge'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                tooltip: 'Follow us on Instagram (@goldenpawdoge)',
              ),
              IconButton(
                icon: Icon(Icons.tiktok, color: gpChromeText(context)),
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://www.tiktok.com/@goldenpawstudios'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                tooltip: 'Follow us on TikTok (@goldenpawstudios)',
              ),
              IconButton(
                icon: const Icon(Icons.facebook, color: Colors.blue),
                onPressed: () {
                  launchUrl(
                    Uri.parse('https://www.facebook.com/GoldenPawDogeHub'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                tooltip: 'Follow us on Facebook',
              ),
            ],
          ),
          const SizedBox(height: 10),
          // A real button (not GitHub's embedded widget, whose taps didn't
          // reach GitHub) that opens the Sponsors page in a new tab.
          Center(
            child: OutlinedButton.icon(
              onPressed: () {
                launchUrl(
                  Uri.parse('https://github.com/sponsors/ludogx1-cpu'),
                  mode: LaunchMode.externalApplication,
                );
              },
              icon: const Icon(Icons.favorite_border, size: 16, color: Color(0xFFDB61A2)),
              label: Text(
                'Sponsor',
                style: TextStyle(color: gpChromeText(context), fontWeight: FontWeight.w600, fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: gpChromeText(context).withValues(alpha: 0.35)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(height: 1, width: 250, color: kGold.shade700),
          const SizedBox(height: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const PulsatingSecurityText(),
              const SizedBox(height: 12),
              Text(
                "© 2026 Golden Paw. All rights reserved.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: gpChromeMuted(context)),
              ),
              const SizedBox(height: 4),
              Text(
                "18+ only. Golden Paw is entertainment, not an investment. No deposit needed to play. Not authorised by the FCA. Not financial advice. Crypto values can go down as well as up.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: gpChromeMuted(context)),
              ),
              const SizedBox(height: 4),
              Text(
                "Google is a trademark of Google LLC.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: gpChromeMuted(context)),
              ),
              const SizedBox(height: 4),
              Text(
                "Made with ❤️ by Luke in England, UK",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: gpChromeGold(context),
                ),
              ),
              SizedBox(height: 4),
              Text(
                "In loving memory of Butch the Pug & Jack the Jack",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: gpChromeGold(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PulsatingSecurityText extends StatefulWidget {
  const PulsatingSecurityText({super.key});

  @override
  State<PulsatingSecurityText> createState() => _PulsatingSecurityTextState();
}

/// Pulses only while it is on screen. The footer sits at the bottom of long
/// pages, and a pulse left running while scrolled out of view still makes
/// Flutter draw a new frame of the whole page on every screen refresh.
class _PulsatingSecurityTextState extends State<PulsatingSecurityText>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  ScrollPosition? _position;
  bool _reduceMotion = false;
  Size _screen = Size.zero;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the device's "reduce motion" setting: show the text steady
    // (fully lit) instead of pulsing.
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _screen = MediaQuery.sizeOf(context);
    final position = Scrollable.maybeOf(context)?.position;
    if (!identical(position, _position)) {
      _position?.removeListener(_updatePulse);
      _position = position;
      _position?.addListener(_updatePulse);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _updatePulse());
  }

  bool _onScreen() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return rect.overlaps(Offset.zero & _screen);
  }

  void _updatePulse() {
    if (!mounted) return;
    if (_reduceMotion) {
      _controller.stop();
      _controller.value = 1;
      return;
    }
    final onScreen = _onScreen();
    if (onScreen && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!onScreen && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_updatePulse);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // RepaintBoundary: each pulse repaints only this line, not the whole page.
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final value = _controller.value;
          return Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.shield_outlined,
                size: 14,
                color: Colors.greenAccent.withValues(alpha: 0.5 + (0.5 * value)),
                shadows: [
                  Shadow(
                    color: Colors.greenAccent.withValues(alpha: 0.8 * value),
                    blurRadius: 10 * value,
                  ),
                ],
              ),
              const SizedBox(width: 6),
              Text(
                '256-Bit SSL Encryption • Secured by Cloudflare',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.greenAccent.withValues(
                    alpha: 0.7 + (0.3 * value),
                  ),
                  shadows: [
                    Shadow(
                      color: Colors.greenAccent.withValues(alpha: 0.6 * value),
                      blurRadius: 8 * value,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
