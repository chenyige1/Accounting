import 'package:flutter/material.dart';

import '../models.dart';
import '../state/app_state.dart';
import '../utils.dart';

class EntryTile extends StatelessWidget {
  const EntryTile({
    required this.entry,
    required this.state,
    required this.onTap,
    this.showDate = false,
    super.key,
  });

  final LedgerEntry entry;
  final AppState state;
  final VoidCallback onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final category = state.categoryById(entry.categoryId);
    final account = state.accountById(entry.accountId);
    final isIncome = entry.type == EntryType.income;
    final isTransfer = entry.type == EntryType.transfer;
    final color = isTransfer
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : isIncome
        ? const Color(0xFF247A5D)
        : const Color(0xFFB74342);
    final parent = state.categoryById(category?.parentId);
    final toAccount = entry.toAccountId == null
        ? null
        : state.accountById(entry.toAccountId!);
    final details = [
      if (entry.note.isNotEmpty) entry.note,
      if (isTransfer)
        '${account?.name ?? '未知账户'} → ${toAccount?.name ?? '未知账户'}'
      else
        account?.name ?? '未知账户',
      if (showDate) formatDate(entry.date),
      formatTime(entry.date),
    ];
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: CircleAvatar(
        radius: 21,
        backgroundColor: color.withValues(alpha: .12),
        child: Text(
          isTransfer ? '↔️' : (category?.icon ?? '🧾'),
          style: const TextStyle(fontSize: 21),
        ),
      ),
      title: Text(
        isTransfer
            ? '账户转账'
            : [
                if (parent != null) parent.name,
                category?.name ?? '未分类',
              ].join(' / '),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        details.join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        isTransfer
            ? formatMoney(entry.amount)
            : formatSignedMoney(entry.amount, positive: isIncome),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    );
  }
}
