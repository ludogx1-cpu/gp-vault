import 'package:flutter/material.dart';

import '../src/user_provider.dart';

/// Price and checkout for "Golden Paw Ad-Free", a one-off purchase that
/// removes display ads (it never changes rewards).
const String kAdFreePrice = '£2.99';

/// Stripe Payment Link for Golden Paw Ad-Free. The player's uid is added as
/// `client_reference_id` so the backend webhook knows whose account to unlock.
const String kAdFreePaymentLink = 'https://buy.stripe.com/7sY3cx52Y0yKaVu8Gf0gw0a';

/// Builds the checkout link for [uid], or null if checkout isn't set up yet.
Uri? adFreeCheckoutUri(String uid, {String? email}) {
  if (kAdFreePaymentLink.isEmpty) return null;
  final base = Uri.parse(kAdFreePaymentLink);
  return base.replace(queryParameters: {
    ...base.queryParameters,
    'client_reference_id': uid,
    if (email != null && email.isNotEmpty) 'prefilled_email': email,
  });
}

/// Hides [child] (an ad) for players who bought Golden Paw Ad-Free.
class AdFreeGate extends StatelessWidget {
  final Widget child;
  const AdFreeGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: UserProvider.adFree,
      builder: (context, isAdFree, child) =>
          isAdFree ? const SizedBox.shrink() : child!,
      child: child,
    );
  }
}
