import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass_kit.dart';

/// One label/value row of a Profile or Settings card. [onTap] makes it a button ([action] is
/// read after it, e.g. "Edit"). [toggle] adds a switch at the end, its own control.
class InfoItem {
  const InfoItem(this.label, this.value, {this.highlight = false, this.onTap, this.action = 'Open', this.toggle, this.onToggle});
  final String label;
  final String value;
  final bool highlight;
  final VoidCallback? onTap;
  final String action;
  final bool? toggle;
  final ValueChanged<bool>? onToggle;
}

/// A titled glass card of [InfoItem] rows, with an optional note under it.
class InfoSection extends StatelessWidget {
  const InfoSection(this.title, this.items, {super.key, this.note});
  final String title;
  final List<InfoItem> items;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Semantics(header: true, child: Text(title, style: text.titleMedium)),
        ),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [for (var i = 0; i < items.length; i++) _InfoRow(items[i], last: i == items.length - 1)],
          ),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(note!, style: text.bodySmall?.copyWith(color: Q.textSecondary)),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.row, {required this.last, this.chevron = true});
  final InfoItem row;
  final bool last, chevron;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final border = BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Q.track)));
    if (row.toggle != null) {
      return DecoratedBox(
        decoration: border,
        child: Row(
          children: [
            Expanded(child: _InfoRow(InfoItem(row.label, row.value, onTap: row.onTap, action: row.action), last: true, chevron: false)),
            const SizedBox(width: 12),
            Semantics(label: row.label, child: Switch(value: row.toggle!, onChanged: row.onToggle)),
          ],
        ),
      );
    }
    final content = Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: border,
      child: Row(
        children: [
          Expanded(
            child: Text(
              row.label,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500, color: Q.text),
            ),
          ),
          Expanded(
            child: Text(
              row.value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(color: row.highlight ? Q.lavender : Q.textSecondary),
            ),
          ),
          if (row.onTap != null && chevron) ...[
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, size: 18, color: Q.placeholder),
          ],
        ],
      ),
    );
    if (row.onTap == null) {
      return Semantics(label: '${row.label}, ${row.value}', excludeSemantics: true, child: content);
    }
    return Semantics(
      button: true,
      label: '${row.label}, ${row.value}. ${row.action}',
      excludeSemantics: true,
      child: InkWell(onTap: row.onTap, child: content),
    );
  }
}
