import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/crypto/secure_cache_service.dart';

/// Abandons this device's account. An anonymous account can't be signed back
/// into, so rejoining takes a new invite code.
Future<void> confirmAndResetDevice(BuildContext context, {String? warning}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Reset this device?'),
      content: Text(
        'You will lose access on this device and need a new invite code from '
        'an admin to rejoin.'
        '${warning == null ? '' : '\n\n$warning'}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            'Reset',
            style: TextStyle(color: Theme.of(ctx).colorScheme.error),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true) return;

  await SecureCacheService().clearSession();
  await Supabase.instance.client.auth.signOut();

  if (context.mounted) {
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }
}
