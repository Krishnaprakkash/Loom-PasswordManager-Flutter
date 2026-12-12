import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/auth/device_auth_service.dart';
import '../core/crypto/secure_cache_service.dart';
import '../core/widgets/loom_logo.dart';
import '../features/auth/device_unlock_screen.dart';
import '../features/auth/auth_repository.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _failed = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _decide();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    // Hold the native splash until the logo is decoded, so it never blinks.
    final binding = WidgetsBinding.instance..deferFirstFrame();
    precacheImage(LoomLogo.image, context)
        .whenComplete(binding.allowFirstFrame);
  }

  Future<void> _decide() async {
    final cache = SecureCacheService();
    final hasSession = await cache.hasCachedSession();
    final hasDeviceLock = await DeviceAuthService().isAvailable();

    if (!mounted) return;

    if (hasSession && hasDeviceLock) {
      // No transition: the next screen has the logo in the same place.
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        settings: const RouteSettings(name: '/device-unlock'),
        transitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const DeviceUnlockScreen(),
      ));
    } else {
      await _signInAndRoute();
    }
  }

  Future<void> _signInAndRoute() async {
    if (_failed) setState(() => _failed = false);
    try {
      final auth = AuthRepository();
      await auth.ensureSignedIn();
      final userKeys = await auth.fetchUserKeys();

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(
        userKeys == null ? '/setup-master-password' : '/unlock',
      );
    } catch (e) {
      debugPrint('Sign-in failed: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LogoScreen(
      children: [
        if (_failed) ...[
          const Text(
            'Could not connect. Check your internet.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _signInAndRoute,
            child: const Text('Retry'),
          ),
        ] else
          const CircularProgressIndicator(semanticsLabel: 'Loading'),
      ],
    );
  }
}
