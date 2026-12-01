import 'package:flutter/material.dart';
import 'package:gp_faucet/src/brand_colors.dart';

import 'universal_web_view/universal_web_view.dart';

/// Newsletter sign-up: Substack's own subscribe form for the Golden Paw
/// Studios newsletter (goldenpawstudios.substack.com). People who sign up
/// here go straight onto the Substack list, so there's nothing to import.
class NewsletterSubscribeWidget extends StatelessWidget {
  const NewsletterSubscribeWidget({super.key});

  static const double _height = 320;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Container(
          width: double.infinity,
          height: _height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: kGold.withValues(alpha: 0.5)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: UniversalWebView.create(
              key: const ValueKey('substack-embed'),
              viewType: 'substack-embed',
              height: _height,
            ),
          ),
        ),
      ),
    );
  }
}
