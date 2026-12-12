import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/family_invite_service.dart';
import '../services/unlock_service.dart';
import '../../../core/crypto/sodium_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/button_spinner.dart';

class AddFamilyMemberScreen extends ConsumerStatefulWidget {
  const AddFamilyMemberScreen({super.key});

  @override
  ConsumerState<AddFamilyMemberScreen> createState() =>
      _AddFamilyMemberScreenState();
}

class _AddFamilyMemberScreenState
    extends ConsumerState<AddFamilyMemberScreen> {
  String? _code;
  bool _saving = false;
  String? _error;
  List<VaultMember> _members = [];
  bool _grantAdmin = false;
  final _myId = Supabase.instance.client.auth.currentUser?.id;

  bool get _isAdmin => _members.any((m) => m.userId == _myId && m.isAdmin);
  bool _loadingMembers = true;
  UnlockResult? _unlock;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_unlock == null) {
      _unlock = ModalRoute.of(context)!.settings.arguments as UnlockResult;
      _loadMembers(_unlock!);
    }
  }

  Future<void> _loadMembers(UnlockResult unlock) async {
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final service = FamilyInviteService(crypto);
      final members = await service.fetchMembers(unlock.vaultId);
      if (mounted) {
        setState(() {
          _members = members;
          _loadingMembers = false;
        });
      }
    } catch (e) {
      debugPrint('Load members failed: $e');
      if (mounted) {
        setState(() {
          _error = 'Couldn’t load members. Check your connection, then '
              'reopen this screen.';
          _loadingMembers = false;
        });
      }
    }
  }

  Future<void> _setRole(
    UnlockResult unlock,
    VaultMember member,
    bool admin,
  ) async {
    setState(() => _error = null);
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      await FamilyInviteService(crypto).setMemberRole(
        vaultId: unlock.vaultId,
        userId: member.userId,
        admin: admin,
      );
      await _loadMembers(unlock);
    } catch (e) {
      debugPrint('Role change failed: $e');
      if (!mounted) return;
      setState(() => _error = e.toString().contains('last_admin')
          ? 'The vault needs at least one admin. Promote someone else first.'
          : 'Couldn’t change the role. Check your connection and try again.');
    }
  }

  Future<void> _generate(UnlockResult unlock) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final code = await FamilyInviteService(crypto).createInvite(
        vaultId: unlock.vaultId,
        vaultKey: unlock.vaultKey,
        grantAdmin: _grantAdmin,
      );
      if (mounted) setState(() => _code = code);
    } catch (e) {
      debugPrint('Invite failed: $e');
      if (mounted) {
        setState(() => _error =
            'Couldn’t create a code. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Code copied')));
  }

  @override
  Widget build(BuildContext context) {
    final unlock =
        ModalRoute.of(context)!.settings.arguments as UnlockResult;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Invite family member')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _loadingMembers || _isAdmin
                ? 'Share a code with a family member, or with someone who '
                    'needs back in. They enter it after creating their master '
                    'password.'
                : 'Only admins can create invite codes. Ask an admin for one.',
            style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          if (_code != null) ...[
            Center(
              child: FittedBox(
                child: SelectableText(
                  _code!,
                  style: AppTheme.logoStyleSmall(context),
                ),
              ),
            ),
            Text(
              'Single use, expires in 24 hours',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
            ),
            Center(
              child: TextButton.icon(
                onPressed: () => _copy(_code!),
                icon: const Icon(Icons.copy),
                label: const Text('Copy code'),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (_error != null) ...[
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: 8),
          ],
          if (_isAdmin) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Join as admin'),
              value: _grantAdmin,
              // A code keeps the role it was made with, so clear the old one.
              onChanged: _saving
                  ? null
                  : (v) => setState(() {
                        _grantAdmin = v;
                        _code = null;
                      }),
            ),
            Center(
              child: ElevatedButton(
                onPressed: _saving ? null : () => _generate(unlock),
                child: _saving
                    ? const ButtonSpinner()
                    : const Text('Generate invite code'),
              ),
            ),
          ],
          const SizedBox(height: 32),
          Text('Current members', style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          if (_loadingMembers)
            const Center(child: CircularProgressIndicator())
          else
            for (final member in _members)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person),
                title: Text(member.name),
                subtitle: member.isAdmin ? const Text('Admin') : null,
                trailing: _isAdmin
                    ? PopupMenuButton<bool>(
                        tooltip: 'Options for ${member.name}',
                        onSelected: (admin) => _setRole(unlock, member, admin),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: !member.isAdmin,
                            child: Text(member.isAdmin
                                ? 'Remove admin'
                                : 'Make admin'),
                          ),
                        ],
                      )
                    : null,
              ),
        ],
      ),
    );
  }
}
