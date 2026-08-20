import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_vault/features/vault/screens/add_family_member_screen.dart';
import 'package:password_vault/features/vault/screens/add_item_screen.dart';
import 'package:password_vault/features/vault/screens/edit_item_screen.dart';
import 'package:password_vault/features/vault/screens/settings_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/network/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'app/splash_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/setup_master_password_screen.dart';
import 'features/auth/unlock_screen.dart';
import 'features/auth/pin_setup_screen.dart';
import 'features/auth/pin_unlock_screen.dart';
import 'features/vault/screens/vault_screen.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );
  runApp(const ProviderScope(child: PasswordVaultApp()));
}

class PasswordVaultApp extends ConsumerWidget {
  const PasswordVaultApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      builder: (context, child) {
        return AnimatedTheme(
          data: themeMode == ThemeMode.dark ? AppTheme.dark : AppTheme.light,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCirc,
          child: child!,
        );
      },
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        '/setup-master-password': (context) =>
            const SetupMasterPasswordScreen(),
        '/unlock': (context) => const UnlockScreen(),
        '/setup-pin': (context) => const PinSetupScreen(),
        '/pin-unlock': (context) => const PinUnlockScreen(),
        '/vault': (context) => const VaultScreen(),
        '/add-item': (context) => const AddItemScreen(),
        '/edit-item': (context) => const EditItemScreen(),
        '/add-family-member': (context) => const AddFamilyMemberScreen(),
        '/settings': (context) => const SettingsScreen(),
      },
    );
  }
}