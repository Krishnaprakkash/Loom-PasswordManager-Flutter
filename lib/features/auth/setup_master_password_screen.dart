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

  /// Null until the server has answered.
  bool? _vaultExists;
  bool _joining = false;

  bool get _signingIn => _vaultExists == true && !_joining;

  @override
  void initState() {
    super.initState();
    _checkVault();
  }

  Future<void> _checkVault() async {
    setState(() => _error = null);
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final exists = await VaultSetupService(crypto).anyVaultExists();
      if (mounted) setState(() => _vaultExists = exists);
    } catch (e) {
      debugPrint('Vault check failed: $e');
      if (mounted) {
        setState(() => _error = 'Could not connect. Check your internet.');
      }
    }
  }

  Future<void> _handleSignIn() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _passwordController.text.isEmpty) {
      setState(() => _error = 'Enter your name and master password.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final result = await UnlockService(crypto)
          .signInExisting(name, _passwordController.text);

      await DeviceAuthService().cacheIfProtected(result);

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/vault', arguments: result);
    } on InvalidLoginException {
      if (mounted) {
        setState(() => _error = 'Name or master password is wrong, or too many '
            'attempts. Try again later.');
      }
    } catch (e) {
      debugPrint('Sign-in failed: $e');
      if (mounted) {
        setState(() =>
            _error = 'Sign-in failed. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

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
      if (_vaultExists!) {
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
    if (_vaultExists == null) {
      return AuthScaffold(
        children: [
          const LoomLogo(),
          const SizedBox(height: 24),
          if (_error == null)
            const CircularProgressIndicator(semanticsLabel: 'Loading')
          else ...[
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _checkVault,
              child: const Text('Retry'),
            ),
          ],
        ],
      );
    }
    return AuthScaffold(
      children: [
        const LoomLogo(),
        const SizedBox(height: 16),
        AppTheme.logo(context),
        Text(
          _signingIn
              ? 'Sign in'
              : _joining
                  ? 'Join vault'
                  : 'Create master password',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22),
        ),
        const SizedBox(height: 8),
        Text(
          _signingIn
              ? 'Use the name and master password you already have.'
              : 'This encrypts your vault. It is never sent to the server.\n'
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
          decoration: InputDecoration(
            labelText: 'Master password',
            hintText: _signingIn ? null : 'At least 12 characters',
          ),
          obscureText: true,
          textInputAction:
              _signingIn ? TextInputAction.done : TextInputAction.next,
          onSubmitted: (_) =>
              _signingIn && !_loading ? _handleSignIn() : null,
        ),
        if (!_signingIn) ...[
          const SizedBox(height: 16),
          TextField(
            controller: _confirmController,
            decoration: const InputDecoration(labelText: 'Confirm password'),
            obscureText: true,
            onSubmitted: (_) => _loading ? null : _handleSetup(),
          ),
        ],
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
                onPressed: _signingIn ? _handleSignIn : _handleSetup,
                child: Text(_signingIn
                    ? 'Sign in'
                    : _joining
                        ? 'Continue'
                        : 'Create vault'),
              ),
        if (_vaultExists!) ...[
          const SizedBox(height: 16),
          TextButton(
            onPressed: _loading
                ? null
                : () => setState(() {
                      _joining = !_joining;
                      _error = null;
                    }),
            child: Text(
              _joining
                  ? 'Already a member? Sign in'
                  : 'New member? Join with an invite code',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }
}
