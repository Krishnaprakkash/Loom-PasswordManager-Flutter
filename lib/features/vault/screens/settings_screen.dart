import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/backup_service.dart';
import '../services/family_invite_service.dart';
import '../../auth/reset_device.dart';
import '../services/unlock_service.dart';
import '../../../core/crypto/sodium_provider.dart';
import '../../../core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/crypto/secure_cache_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;
  List<VaultMember>? _members;
  final _myId = Supabase.instance.client.auth.currentUser?.id;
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
      final members =
          await FamilyInviteService(crypto).fetchMembers(unlock.vaultId);
      if (mounted) setState(() => _members = members);
    } catch (_) {
      // Offline: the role just shows as unknown.
    }
  }

  String get _role {
    final me = _members?.where((m) => m.userId == _myId).firstOrNull;
    if (me == null) return 'unknown';
    return me.isAdmin ? 'Admin' : 'Member';
  }

  Future<void> _reset() async {
    final admins = _members?.where((m) => m.isAdmin).toList();
    final onlyAdmin =
        admins != null && admins.length == 1 && admins.first.userId == _myId;
    await confirmAndResetDevice(
      context,
      warning: onlyAdmin
          ? 'You are the only admin. Unless you already hold a code that joins '
              'as admin, nobody will be able to create codes.'
          : null,
    );
  }

  Future<String?> _promptPassword(String action) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm master password'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Master password'),
          onSubmitted: (value) => Navigator.of(ctx).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: Text(action),
          ),
        ],
      ),
    );
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _export(UnlockResult unlock) async {
    final password = await _promptPassword('Export');
    if (password == null || password.isEmpty) return;
    setState(() => _busy = true);
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final path = await BackupService(crypto)
          .exportBackup(password: password, unlock: unlock);
      _showMessage('Backup saved to $path');
    } catch (e) {
      debugPrint('Export failed: $e');
      if (!e.toString().contains('cancelled')) {
        _showMessage('Export failed. Choose another location and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import(UnlockResult unlock) async {
    final password = await _promptPassword('Import');
    if (password == null || password.isEmpty) return;
    setState(() => _busy = true);
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final count = await BackupService(crypto)
          .importBackup(password: password, unlock: unlock);
      _showMessage('Imported $count item(s)');
    } catch (e) {
      debugPrint('Import failed: $e');
      if (e.toString().contains('Wrong password')) {
        _showMessage('Import failed. Check the password and the backup file.');
      } else if (!e.toString().contains('cancelled')) {
        _showMessage('Import failed. Choose a Loom backup file and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _lock() async {
    await SecureCacheService().clearSession();
    if (mounted) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil('/unlock', (route) => false);
    }
  }

  Future<void> _inviteMembers(UnlockResult unlock) async {
    await Navigator.of(context)
        .pushNamed('/add-family-member', arguments: unlock);
    // Roles may have changed there.
    if (mounted) await _loadMembers(unlock);
  }

  @override
  Widget build(BuildContext context) {
    final unlock =
        ModalRoute.of(context)!.settings.arguments as UnlockResult;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const _SectionHeader('Backup'),
                _SettingsTile(
                  icon: Icons.upload_file,
                  label: 'Export encrypted backup',
                  onTap: () => _export(unlock),
                ),
                const SizedBox(height: 12),
                _SettingsTile(
                  icon: Icons.download,
                  label: 'Import encrypted backup',
                  onTap: () => _import(unlock),
                ),
                const _SectionHeader('Vault'),
                _SettingsTile(
                  icon: Icons.person_add,
                  label: 'Invite members',
                  onTap: () => _inviteMembers(unlock),
                ),
                const SizedBox(height: 12),
                _SettingsTile(
                  icon: Icons.lock,
                  label: 'Lock',
                  onTap: _lock,
                ),
                const _SectionHeader('Danger zone'),
                _SettingsTile(
                  icon: Icons.restart_alt,
                  label: 'Reset this device',
                  color: theme.colorScheme.error,
                  onTap: _reset,
                ),
                const SizedBox(height: 24),
                ExpansionTile(
                  title: Text('Device info', style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                  shape: const Border(),
                  children: [
                    SelectableText(
                      'Role: $_role\nID: $_myId',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _SettingsTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardColor(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 15, color: color),
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
