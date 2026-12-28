import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;

import '../api_constants.dart';
import '../src/admob_service.dart';
import '../src/firebase_service.dart';
import 'package:gp_faucet/src/brand_colors.dart';

/// The offer shown to players before they choose to watch an advert.
String gpawsAdLabel(int reward) => 'Watch an ad for $reward GPAWS';

/// Lets signed-in Android players choose to watch an advert for GPAWS.
///
/// Nothing plays until the player taps. The GPAWS are added by the server once
/// Google confirms the advert was finished (see backend gpawsRoutes.js), so
/// this widget never changes a balance itself.
class GpawsAdButton extends StatefulWidget {
  const GpawsAdButton({super.key});

  @override
  State<GpawsAdButton> createState() => _GpawsAdButtonState();
}

class _GpawsAdButtonState extends State<GpawsAdButton> {
  StreamSubscription<User?>? _authSub;
  int _reward = 0;
  int _remaining = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (!AdMobService.supportsRewarded) return;
    AdMobService.adsReady.addListener(_refresh);
    _authSub = FirebaseAuth.instance.authStateChanges().listen((_) => _refresh());
  }

  @override
  void dispose() {
    AdMobService.adsReady.removeListener(_refresh);
    _authSub?.cancel();
    super.dispose();
  }

  /// Asks the server whether this player can watch another advert today.
  Future<void> _refresh() async {
    if (!mounted) return;
    if (!AdMobService.adsReady.value || FirebaseAuth.instance.currentUser == null) {
      setState(() => _remaining = 0);
      return;
    }
    try {
      final response = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/gpaws/ad-status'),
        headers: await getAuthHeaders(),
      );
      if (!mounted || response.statusCode != 200) return;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      setState(() {
        _reward = (data['reward'] as num?)?.toInt() ?? 0;
        _remaining = (data['remaining'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {
      // Offline: keep whatever was shown before.
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _done() {
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _watch() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (_busy || uid == null) return;
    setState(() => _busy = true);
    try {
      await RewardedAd.load(
        adUnitId: AdMobService.activeRewardedAdUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) => _show(ad, uid),
          onAdFailedToLoad: (error) {
            debugPrint('Rewarded ad failed to load: $error');
            _say('No ad is available right now. Please try again later.');
            _done();
          },
        ),
      );
    } catch (e) {
      debugPrint('Rewarded ad error: $e');
      _say('No ad is available right now. Please try again later.');
      _done();
    }
  }

  Future<void> _show(RewardedAd ad, String uid) async {
    // The player may have left the page or signed out while the ad loaded.
    if (!mounted || FirebaseAuth.instance.currentUser?.uid != uid) {
      ad.dispose();
      _done();
      return;
    }
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _done();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Rewarded ad failed to show: $error');
        ad.dispose();
        _say('That ad could not be shown. Please try again later.');
        _done();
      },
    );
    try {
      // Tells our server whose GPAWS to add. Must be set before showing.
      await ad.setServerSideOptions(ServerSideVerificationOptions(userId: uid));
      await ad.show(onUserEarnedReward: (_, _) {
        if (mounted) setState(() => _remaining = _remaining > 0 ? _remaining - 1 : 0);
        _say('Thanks for watching! Your $_reward GPAWS are on their way 🐾');
      });
    } catch (e) {
      debugPrint('Rewarded ad error: $e');
      ad.dispose();
      _say('That ad could not be shown. Please try again later.');
      _done();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_reward <= 0 || _remaining <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: OutlinedButton.icon(
        onPressed: _busy ? null : _watch,
        icon: _busy
            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.play_circle_outline, size: 16),
        label: Text(
          _busy ? 'Loading ad...' : '${gpawsAdLabel(_reward)} ($_remaining left today)',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: Theme.of(context).brightness == Brightness.dark ? kGold : kGold.shade800,
          side: BorderSide(color: kGold.withValues(alpha: 0.6)),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
      ),
    );
  }
}
