import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/decrypted_vault_item.dart';
import '../../../core/theme/app_theme.dart';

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
    final card = Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.cardColor(context),
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _expanded ? _buildExpanded(item) : _buildCondensed(item),
        ),
      ),
    );

    if (_isDesktop) {
      return card;
    }

    return Dismissible(
      key: ValueKey(item.id),
      background: _swipeBackground(
        color: AppTheme.accentTeal,
        icon: Icons.edit,
        alignment: Alignment.centerLeft,
      ),
      secondaryBackground: _swipeBackground(
        color: AppTheme.accentRed,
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
    );
  }

  Widget _swipeBackground({
    required Color color,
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
      child: Icon(icon, color: Colors.black),
    );
  }

  Widget _buildCondensed(DecryptedVaultItem item) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.tags.isNotEmpty) _TagRow(tags: item.tags),
              const SizedBox(height: 8),
              Text(
                item.title,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.tags.isNotEmpty) _TagRow(tags: item.tags),
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 10),
                  _Pill(text: item.username),
                  const SizedBox(height: 8),
                  _Pill(
                    text: _reveal
                        ? item.password
                        : '*' * item.password.length,
                    trailing: InkWell(
                      onTap: () => setState(() => _reveal = !_reveal),
                      child: Icon(
                        _reveal ? Icons.visibility_off : Icons.visibility,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_isDesktop) _buildMenu(),
          ],
        ),
        if (item.notes.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.only(left: 14),
            child: Text('Note:', style: TextStyle(fontSize: 13, color: Colors.grey)),
          ),
          const SizedBox(height: 4),
          _Pill(text: item.notes, maxLines: 4),
        ],
      ],
    );
  }

  Widget _buildMenu() {
  return PopupMenuButton<String>(
    icon: const Icon(Icons.more_vert),
    color: AppTheme.cardColor(context),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    ),
    onSelected: (value) {
      if (value == 'edit') widget.onEdit();
      if (value == 'delete') widget.onDelete();
    },
    itemBuilder: (context) => const [
      PopupMenuItem(value: 'edit', child: Text('Edit')),
      PopupMenuItem(value: 'delete', child: Text('Delete')),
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
  final Widget? trailing;
  final int maxLines;

  const _Pill({required this.text, this.trailing, this.maxLines = 1});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.fieldBg(context),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}