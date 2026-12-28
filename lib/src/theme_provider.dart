import 'package:flutter/material.dart';
import 'package:gp_faucet/src/brand_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  static const _prefsKey = 'is_dark_mode';
  bool _isDarkMode = true;

  bool get isDarkMode => _isDarkMode;

  Future<void> loadSavedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefsKey);
      if (saved != null && saved != _isDarkMode) {
        _isDarkMode = saved;
        notifyListeners();
      }
    } catch (_) {
      // Ignore storage failures and keep default dark mode.
    }
  }

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setBool(_prefsKey, _isDarkMode))
        .catchError((_) => false);
  }

  // Dark mode gradient: 80% black to 20% amber, diagonal from top-left to bottom-right
  Gradient get darkModeGradient {
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.black87,
        Colors.black87.withValues(alpha: 0.98),
        Color.lerp(Colors.black87, kGold, 0.15)!,
        Color.lerp(Colors.black87, kGold, 0.20)!,
      ],
      stops: const [0.0, 0.6, 0.8, 1.0],
    );
  }

  // Dark grey color for boxes (not too dark)
  Color get darkGreyBoxColor => const Color(0xFF2A2A2A);

  // Dark grey border color
  Color get darkGreyBorder => const Color(0xFF3A3A3A);

  ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: ColorScheme.fromSeed(
        seedColor: kGold,
        brightness: Brightness.light,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
        titleTextStyle: TextStyle(
          color: Colors.black87,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: TextStyle(color: Colors.black87),
      ),
    );
  }

  ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.black87,
      primaryColor: Colors.black87,
      colorScheme: ColorScheme.fromSeed(
        seedColor: kGold,
        brightness: Brightness.dark,
      ),
      textTheme: ThemeData.dark().textTheme.apply(
        bodyColor: Colors.white70,
        displayColor: Colors.white,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkGreyBoxColor,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: const TextStyle(color: Colors.white70),
      ),
    );
  }
}

// Global theme provider instance
final themeProvider = ThemeProvider();


// --- GLOBAL THEME CONSTANTS 🚀 ---



const kAppBarColor = kCharcoal;
const kAppBarIconColor = kGold;
const kAppBarLogoColor = Colors.white;
const kTextColorOnBlack = Colors.white;

// --- Header, footer, bottom bar and sidebar ("chrome") colours ---
// They follow the app's light/dark mode. Reading Theme.of(context) makes the
// widget rebuild when the mode is switched.
bool _isDarkChrome(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// Background: Charcoal in dark mode, light grey in light mode.
Color gpChromeColor(BuildContext context) =>
    _isDarkChrome(context) ? kCharcoal : kChromeLight;

/// Brand gold on the chrome background (a deeper gold on light grey so it
/// stays readable).
Color gpChromeGold(BuildContext context) =>
    _isDarkChrome(context) ? kGold : kGold.shade700;

/// Main text on the chrome background.
Color gpChromeText(BuildContext context) =>
    _isDarkChrome(context) ? Colors.white70 : Colors.black87;

/// Secondary text and icons on the chrome background.
Color gpChromeMuted(BuildContext context) =>
    _isDarkChrome(context) ? Colors.white54 : Colors.black54;

/// Dividers and edges on the chrome background.
Color gpChromeBorder(BuildContext context) =>
    _isDarkChrome(context) ? const Color(0xFF3A3A3A) : const Color(0xFFD6D6D6);

Color gpBrownText(BuildContext context, {Color darkColor = Colors.white70}) {
  return themeProvider.isDarkMode ? darkColor : Colors.black87;
}
