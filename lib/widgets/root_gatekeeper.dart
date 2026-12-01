import 'auth_dialog.dart';
import '../screens/landing_page.dart';
import '../screens/mobile_auth_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:gp_faucet/src/brand_colors.dart';
class RootGatekeeper extends StatelessWidget {
  const RootGatekeeper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: kGold)),
          );
        }
        if (snapshot.hasData && kIsWeb) {
          // On the website everyone lands on the landing page first; for
          // signed-in visitors its buttons go straight to their Shiba.
          return LandingPage(
            onAuthTrigger: (ctx, _) => ctx.go('/faucet'),
          );
        }
        if (snapshot.hasData) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (GoRouterState.of(context).uri.path == '/') {
              context.go('/faucet');
            }
          });
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: kGold)),
          );
        }
        if (!kIsWeb) {
          return const MobileAuthScreen();
        }
        return LandingPage(
          onAuthTrigger: (context, isLogin) {
            showAuthDialogGlobal(context, isLogin);
          },
        );
      },
    );
  }
}
