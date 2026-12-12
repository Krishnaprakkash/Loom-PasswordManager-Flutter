import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/crypto/sodium_provider.dart';
import '../../core/auth/device_auth_service.dart';
import '../vault/services/vault_setup_service.dart';
import '../vault/services/unlock_service.dart';
import '../../core/theme/app_theme.dart';
import 'auth_scaffold.dart';
import '../../core/widgets/loom_logo.dart';

class SetupMasterPasswordScreen extends ConsumerStatefulWidget {
  const SetupMasterPasswordScreen({super.key});

  @override
  ConsumerState<SetupMasterPasswordScreen> createState() =>
      _SetupMasterPasswordScreenState();
}

class _SetupMasterPasswordScreenState
    extends ConsumerState<SetupMasterPasswordScreen> {
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _handleSetup() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter your name.');
      return;
    }
    if (_passwordController.text.length < 12) {
      setState(() => _error = 'Master password must be at least 12 characters.');
      return;
    }
    if (_passwordController.text != _confirmController.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await Supabase.instance.client.auth
          .updateUser(UserAttributes(data: {'display_name': name}));
      final crypto = await ref.read(cryptoServiceProvider.future);
      final setupService = VaultSetupService(crypto);
      final hasVault = await setupService.anyVaultExists();

      if (hasVault) {
        final identityKeyPair =
            await setupService.setupIdentityOnly(_passwordController.text);

        if (!mounted) return;
        Navigator.of(context)
            .pushReplacementNamed('/join-vault', arguments: identityKeyPair);
      } else {
        await setupService.setupNewUser(_passwordController.text);

        final unlockService = UnlockService(crypto);
        final result = await unlockService.unlock(_passwordController.text);

        await DeviceAuthService().cacheIfProtected(result);

        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed('/vault', arguments: result);
      }
    } catch (e) {
      debugPrint('Setup failed: $e');
      if (mounted) {
        setState(() =>
            _error = 'Setup failed. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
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
        Text(
          'Create master password',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22),
        ),
        const SizedBox(height: 8),
        Text(
          'This encrypts your vault. It is never sent to the server.\n'
          'If you forget it, your data cannot be recovered.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(labelText: 'Your name'),
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _passwordController,
          decoration: const InputDecoration(
            labelText: 'Master password',
            hintText: 'At least 12 characters',
          ),
          obscureText: true,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _confirmController,
          decoration: const InputDecoration(labelText: 'Confirm password'),
          obscureText: true,
          onSubmitted: (_) => _loading ? null : _handleSetup(),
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
                onPressed: _handleSetup,
                child: const Text('Create vault'),
              ),
      ],
    );
  }
}
