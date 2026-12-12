import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sodium/sodium_sumo.dart';
import '../../core/auth/device_auth_service.dart';
import '../../core/crypto/sodium_provider.dart';
import '../../core/theme/app_theme.dart';
import 'auth_scaffold.dart';
import '../../core/widgets/loom_logo.dart';
import '../vault/services/family_invite_service.dart';
import 'reset_device.dart';

/// For a signed-in user with a master password who isn't in the vault yet.
/// Expects the user's identity [KeyPair] as the route argument.
class JoinVaultScreen extends ConsumerStatefulWidget {
  const JoinVaultScreen({super.key});

  @override
  ConsumerState<JoinVaultScreen> createState() => _JoinVaultScreenState();
}

class _JoinVaultScreenState extends ConsumerState<JoinVaultScreen> {
  final _codeController = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _handleJoin() async {
    final identityKeyPair =
        ModalRoute.of(context)!.settings.arguments as KeyPair;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final result = await FamilyInviteService(crypto).redeemInvite(
        code: _codeController.text,
        identityKeyPair: identityKeyPair,
      );
      await DeviceAuthService().cacheIfProtected(result);

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/vault', arguments: result);
    } on InvalidInviteException catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } catch (e) {
      debugPrint('Join failed: $e');
      if (mounted) {
        setState(() => _error =
            'Couldn’t join the vault. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthScaffold(
      children: [
        const LoomLogo(),
        const SizedBox(height: 16),
        Text('Loom', style: AppTheme.logoStyleSmall(context)),
        const SizedBox(height: 8),
        Text('Join vault', style: const TextStyle(fontSize: 22)),
        const SizedBox(height: 8),
        Text(
          'Ask a vault admin for an invite code.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _codeController,
          decoration: const InputDecoration(
            labelText: 'Invite code',
            hintText: 'XXXX-XXXX-XXXX',
          ),
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => _handleJoin(),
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
                onPressed: _handleJoin,
                child: const Text('Join vault'),
              ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: _loading ? null : () => confirmAndResetDevice(context),
          child: const Text('Reset this device'),
        ),
      ],
    );
  }
}
