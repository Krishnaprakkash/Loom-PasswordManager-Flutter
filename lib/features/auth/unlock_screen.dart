import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/crypto/sodium_provider.dart';
import '../vault/services/unlock_service.dart';
import '../../core/auth/device_auth_service.dart';
import '../../core/theme/app_theme.dart';
import 'auth_scaffold.dart';
import '../../core/widgets/loom_logo.dart';
import 'reset_device.dart';

class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key});

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _handleUnlock() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final unlockService = UnlockService(crypto);
      final result = await unlockService.unlock(_passwordController.text);

      await DeviceAuthService().cacheIfProtected(result);

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/vault', arguments: result);
    } on NotVaultMemberException catch (e) {
      if (!mounted) return;
      Navigator.of(context)
          .pushReplacementNamed('/join-vault', arguments: e.identityKeyPair);
    } catch (e) {
      debugPrint('Unlock failed: $e');
      if (mounted) {
        setState(() => _error =
            'Couldn’t unlock. Check your master password and connection.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthScaffold(
      children: [
        const LoomLogo(),
        const SizedBox(height: 16),
        AppTheme.logo(context),
        Text('Unlock vault', style: const TextStyle(fontSize: 22)),
        const SizedBox(height: 20),
        TextField(
          controller: _passwordController,
          decoration: const InputDecoration(labelText: 'Master password'),
          obscureText: true,
          onSubmitted: (_) => _handleUnlock(),
        ),
        const SizedBox(height: 24),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        _loading
            ? const CircularProgressIndicator()
            : ElevatedButton(
                onPressed: _handleUnlock,
                child: const Text('Unlock'),
              ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: _loading ? null : () => confirmAndResetDevice(context),
          child: const Text(
            'Forgot password? Reset this device',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
