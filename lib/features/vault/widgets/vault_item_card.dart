import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import '../models/decrypted_vault_item.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/secure_clipboard.dart';

class VaultItemCard extends StatefulWidget {
  final DecryptedVaultItem item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const VaultItemCard({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<VaultItemCard> createState() => _VaultItemCardState();
}

class _VaultItemCardState extends State<VaultItemCard> {
  bool _expanded = false;
  bool _reveal = false;

  bool get _isDesktop =>
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final card = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Material(
        color: AppTheme.cardColor(context),
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() {
            _expanded = !_expanded;
            // Never reopen a card with its password already showing.
            _reveal = false;
          }),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _expanded ? _buildExpanded(item) : _buildCondensed(item),
          ),
        ),
      ),
    );

    if (_isDesktop) return card;

    // Swiping is a shortcut; the expanded card's menu does the same things.
    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Edit'): widget.onEdit,
        const CustomSemanticsAction(label: 'Delete'): widget.onDelete,
      },
      child: Dismissible(
        key: ValueKey(item.id),
        background: _swipeBackground(
          color: AppTheme.accentTeal,
          iconColor: Colors.black,
          icon: Icons.edit,
          alignment: Alignment.centerLeft,
        ),
        secondaryBackground: _swipeBackground(
          color: Theme.of(context).colorScheme.error,
          iconColor: Theme.of(context).colorScheme.onError,
          icon: Icons.delete,
          alignment: Alignment.centerRight,
        ),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            widget.onEdit();
          } else {
            widget.onDelete();
          }
          return false;
        },
        child: card,
      ),
    );
  }

  Widget _swipeBackground({
    required Color color,
    required Color iconColor,
    required IconData icon,
    required Alignment alignment,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(24),
      ),
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Icon(icon, color: iconColor),
    );
  }

  Widget _buildHeading(DecryptedVaultItem item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.tags.isNotEmpty) ...[
          _TagRow(tags: item.tags),
          const SizedBox(height: 8),
        ],
        Text(
          item.title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildCondensed(DecryptedVaultItem item) {
    return Row(
      children: [
        Expanded(child: _buildHeading(item)),
        if (_isDesktop) _buildMenu(),
      ],
    );
  }

  Widget _buildExpanded(DecryptedVaultItem item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildHeading(item)),
            _buildMenu(),
          ],
        ),
        const SizedBox(height: 10),
        if (item.username.isEmpty)
          const _Pill(text: 'No username')
        else
          _Pill(
            text: item.username,
            actions: [_copyButton('Username', item.username)],
          ),
        const SizedBox(height: 8),
        if (item.password.isEmpty)
          const _Pill(text: 'No password')
        else
          _Pill(
            // A fixed-length mask doesn't give away the password's length.
            text: _reveal ? item.password : '••••••••',
            semanticsLabel: _reveal ? null : 'Password hidden',
            actions: [
              IconButton(
                tooltip: _reveal ? 'Hide password' : 'Show password',
                icon: Icon(
                  _reveal ? Icons.visibility_off : Icons.visibility,
                  size: 20,
                ),
                onPressed: () => setState(() => _reveal = !_reveal),
              ),
              _copyButton('Password', item.password),
            ],
          ),
        if (item.notes.isNotEmpty) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Text(
              'Note',
              style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            ),
          ),
          const SizedBox(height: 4),
          _Pill(text: item.notes, maxLines: null),
        ],
      ],
    );
  }

  Widget _copyButton(String what, String value) {
    return IconButton(
      tooltip: 'Copy ${what.toLowerCase()}',
      icon: const Icon(Icons.copy, size: 20),
      onPressed: () async {
        await SecureClipboard.copy(value);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$what copied. Clipboard clears in '
              '${SecureClipboard.clearAfter.inSeconds} seconds.'),
        ));
      },
    );
  }

  Widget _buildMenu() {
    return PopupMenuButton<String>(
      tooltip: 'Item options',
      icon: const Icon(Icons.more_vert),
      color: AppTheme.cardColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      onSelected: (value) {
        if (value == 'edit') widget.onEdit();
        if (value == 'delete') widget.onDelete();
      },
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'edit', child: Text('Edit')),
        PopupMenuItem(
          value: 'delete',
          child: Text(
            'Delete',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
  }
}

class _TagRow extends StatelessWidget {
  final List<String> tags;
  const _TagRow({required this.tags});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: tags
          .map((t) => Chip(
                label: Text(t, style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
                backgroundColor: AppTheme.fieldBg(context),
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ))
          .toList(),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final String? semanticsLabel;
  final List<Widget> actions;
  final int? maxLines;

  const _Pill({
    required this.text,
    this.semanticsLabel,
    this.actions = const [],
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: AppTheme.fieldBg(context),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                text,
                semanticsLabel: semanticsLabel,
                maxLines: maxLines,
                overflow: maxLines == null ? null : TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
