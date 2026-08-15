import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/backup_service.dart';
import '../services/unlock_service.dart';
import '../../../core/crypto/sodium_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  Future<String?> _promptPassword(String title) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Master password'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Confirm'),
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
    final password = await _promptPassword('Confirm master password to export');
    if (password == null || password.isEmpty) return;
    setState(() => _busy = true);
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final path = await BackupService(crypto)
          .exportBackup(password: password, unlock: unlock);
      _showMessage('Backup saved to $path');
    } catch (e) {
      _showMessage('Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import(UnlockResult unlock) async {
    final password = await _promptPassword('Enter backup password');
    if (password == null || password.isEmpty) return;
    setState(() => _busy = true);
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final count = await BackupService(crypto)
          .importBackup(password: password, unlock: unlock);
      _showMessage('Imported $count item(s)');
    } catch (e) {
      _showMessage('Import failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlock =
        ModalRoute.of(context)!.settings.arguments as UnlockResult;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _busy
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.upload_file),
                    title: const Text('Export Encrypted Backup'),
                    onTap: () => _export(unlock),
                  ),
                  ListTile(
                    leading: const Icon(Icons.download),
                    title: const Text('Import Encrypted Backup'),
                    onTap: () => _import(unlock),
                  ),
                ],
              ),
      ),
    );
  }
}