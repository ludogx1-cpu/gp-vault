import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../src/user_provider.dart';
import '../../widgets/widgets.dart';
import 'package:gp_faucet/src/brand_colors.dart';

/// "Golden Paw Ad-Free": a one-off purchase that hides display ads.
/// It never changes rewards; the backend sets `adFree` on the player's
/// account after Stripe confirms the payment.
class AccountAdFreeCard extends StatelessWidget {
  final bool isDark;

  const AccountAdFreeCard({super.key, required this.isDark});

  Future<void> _checkout(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    final uri = user == null ? null : adFreeCheckoutUri(user.uid, email: user.email);
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ad-Free is coming very soon!')),
      );
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't open checkout. Please try again.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.white70 : Colors.black87;
    return ValueListenableBuilder<bool>(
      valueListenable: UserProvider.adFree,
      builder: (context, isAdFree, _) {
        return AnimatedHoverCard(
          backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: kGold, width: isAdFree ? 1.5 : 0.5),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(isAdFree ? Icons.verified : Icons.block, color: kGold),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isAdFree ? "You're Ad-Free 🐾" : 'Golden Paw Ad-Free',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textColor),
                      ),
                    ),
                    if (!isAdFree)
                      const Text(
                        kAdFreePrice,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGold),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  isAdFree
                      ? 'Thank you for supporting Golden Paw! Banner, sponsor and in-app ads are switched off on this account, everywhere you sign in.'
                      : 'Explore Golden Paw without banner, sponsor or in-app ads. One payment, yours forever on this account, on the web and the Android app.',
                  style: TextStyle(fontSize: 13, color: subColor),
                ),
                const SizedBox(height: 6),
                Text(
                  'Ad-Free only removes ads: your Shiba, GPAWS and rewards stay exactly the same. Offerwalls and optional tasks are still there if you want them.',
                  style: TextStyle(fontSize: 12, color: isDark ? Colors.white54 : Colors.black54),
                ),
                if (!isAdFree) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kGold,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _checkout(context),
                      icon: const Icon(Icons.lock_outline, size: 18),
                      label: const Text('Go Ad-Free for $kAdFreePrice', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Secure checkout by Stripe. Your account updates automatically a moment after you pay.',
                    style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black54),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
