import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class TagFilterPill extends StatelessWidget {
  final String? selectedTag;
  final List<String> availableTags;
  final ValueChanged<String?> onChanged;

  const TagFilterPill({
    super.key,
    required this.selectedTag,
    required this.availableTags,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final label = selectedTag ?? 'All';
    return Theme(
      data: Theme.of(context).copyWith(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
      ),
      child: PopupMenuButton<String?>(
        tooltip: '',
        color: AppTheme.fieldBg(context),
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        offset: const Offset(0, 52),
        onSelected: onChanged,
        itemBuilder: (context) => [
          const PopupMenuItem<String?>(value: null, child: Text('All')),
          ...availableTags.map(
            (t) => PopupMenuItem<String?>(value: t, child: Text(t)),
          ),
        ],
        child: Container(
          constraints: const BoxConstraints(minWidth: 110),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).inputDecorationTheme.fillColor,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}