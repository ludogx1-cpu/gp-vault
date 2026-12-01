import 'app_footer.dart';
import 'adsterra_banner.dart';
import 'package:flutter/material.dart';
import '../src/theme_provider.dart';

class PageWithFooter extends StatelessWidget {
  final Widget child;

  /// Shows an Adsterra banner above the footer (hidden for Ad-Free players).
  final bool showAd;

  /// With [showAd], only show the banner on wide screens.
  final bool adWideOnly;

  const PageWithFooter({
    super.key,
    required this.child,
    this.showAd = false,
    this.adWideOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeProvider,
      builder: (context, _) {
        final isDark = themeProvider.isDarkMode;

        return Container(
          decoration: BoxDecoration(
            color: isDark ? null : Colors.white,
            gradient: isDark ? themeProvider.darkModeGradient : null,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SafeArea(
                bottom: true,
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Keep the page content first. When the content is
                        // shorter than the viewport the footer will be pushed
                        // to the bottom by the ConstrainedBox minHeight.
                        Column(
                          children: [
                            child,
                            if (showAd) AdsterraBanner(wideOnly: adWideOnly),
                          ],
                        ),
                        const AppFooter(),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
