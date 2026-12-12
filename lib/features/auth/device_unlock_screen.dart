import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/device_auth_service.dart';
import '../../core/crypto/sodium_provider.dart';
import '../../core/crypto/secure_cache_service.dart';
import '../../core/widgets/loom_logo.dart';
import '../../core/widgets/theme_toggle_button.dart';
import '../vault/services/unlock_service.dart';

class DeviceUnlockScreen extends ConsumerStatefulWidget {
  const DeviceUnlockScreen({super.key});

  @override
  ConsumerState<DeviceUnlockScreen> createState() => _DeviceUnlockScreenState();
}

class _DeviceUnlockScreenState extends ConsumerState<DeviceUnlockScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() => _busy = true);

    final ok = await DeviceAuthService().authenticate();
    if (!mounted) return;
    if (!ok) {
      setState(() => _busy = false);
      return;
    }

    final sodium = await ref.read(sodiumProvider.future);
    final session = await SecureCacheService().readCachedSession(sodium);
    if (!mounted) return;

    if (session == null) {
      Navigator.of(context).pushReplacementNamed('/');
      return;
    }

    Navigator.of(context).pushReplacementNamed(
      '/vault',
      arguments: UnlockResult(
        session.identityKeyPair,
        session.vaultKey,
        session.vaultId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LogoScreen(
      action: const ThemeToggleButton(),
      children: [
        ElevatedButton(
          onPressed: _busy ? null : _unlock,
          child: const Text('Unlock'),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pushReplacementNamed('/unlock'),
          child: const Text('Use master password'),
        ),
      ],
    );
  }
}
