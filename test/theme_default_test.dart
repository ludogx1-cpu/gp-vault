import 'package:flutter_test/flutter_test.dart';
import 'package:gp_faucet/src/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('new visitors get dark mode', () async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeProvider();
    await theme.loadSavedTheme();
    expect(theme.isDarkMode, isTrue);
  });

  test('someone who chose light mode keeps it', () async {
    SharedPreferences.setMockInitialValues({'is_dark_mode': false});
    final theme = ThemeProvider();
    await theme.loadSavedTheme();
    expect(theme.isDarkMode, isFalse);
  });
}
