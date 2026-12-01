import 'package:flutter/material.dart';

import 'ad_free_gate.dart';
import 'smart_fallback_ad.dart';
import 'universal_web_view/universal_web_view.dart';

/// A responsive Adsterra banner for the website and the Android app:
/// 728x90 when there's room, otherwise 300x250. Hidden for Golden Paw
/// Ad-Free players. A Golden Paw partner card sits behind it in case
/// Adsterra has no ad to show.
///
/// Only Adsterra units that are Active in the dashboard are used
/// (728x90, 300x250, 160x300, 160x600).
class AdsterraBanner extends StatelessWidget {
  final EdgeInsetsGeometry padding;

  /// Only show on wide screens (728x90), e.g. on pages that already have a
  /// 300x250 Adsterra slot, so the same unit never appears twice on screen.
  final bool wideOnly;

  const AdsterraBanner({
    super.key,
    this.padding = const EdgeInsets.symmetric(vertical: 16),
    this.wideOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return AdFreeGate(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 744;
          if (wideOnly && !wide) return const SizedBox.shrink();
          final double width = wide ? 728 : 300;
          final double height = wide ? 90 : 250;
          final viewType = wide ? 'adsterra-728x90' : 'adsterra-300x250';
          return Padding(
            padding: padding,
            child: Center(
              child: SizedBox(
                width: width,
                height: height,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    children: [
                      SmartFallbackAd(width: width, height: height),
                      UniversalWebView.create(
                        key: ValueKey(viewType),
                        viewType: viewType,
                        width: width,
                        height: height,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
