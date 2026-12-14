import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../utils.dart';
import '../widgets/entry_tile.dart';
import 'entry_screen.dart';

class LedgerListScreen extends ConsumerWidget {
  const LedgerListScreen({
    required this.title,
    required this.period,
    required this.type,
    this.yearly = false,
    this.rootCategoryId,
    super.key,
  });

  final String title;
  final DateTime period;
  final EntryType type;
  final bool yearly;
  final int? rootCategoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final periodEntries = yearly
        ? state.entriesForYear(period.year)
        : state.entriesForMonth(period);
    final entries = periodEntries.where((entry) {
      if (entry.type != type) return false;
      final rootId = state.rootCategory(entry.categoryId)?.id ?? 0;
      return rootCategoryId == null || rootId == rootCategoryId;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          LedgerResultsTotal(entries: entries),
          Expanded(
            child: LedgerResultsList(entries: entries, state: state),
          ),
        ],
      ),
    );
  }
}

class LedgerResultsTotal extends StatelessWidget {
  const LedgerResultsTotal({required this.entries, super.key});

  final List<LedgerEntry> entries;

  @override
  Widget build(BuildContext context) {
    final total = entries.fold<int>(0, (sum, entry) => sum + entry.amount);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 4,
            children: [
              Text('共 ${entries.length} 笔'),
              Text(
                '合计 ${formatMoney(total)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LedgerResultsList extends StatelessWidget {
  const LedgerResultsList({
    required this.entries,
    required this.state,
    super.key,
  });

  final List<LedgerEntry> entries;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const Center(child: Text('没有符合条件的账单'));
    }

    final grouped = <DateTime, List<LedgerEntry>>{};
    for (final entry in entries) {
      final date = DateTime(entry.date.year, entry.date.month, entry.date.day);
      grouped.putIfAbsent(date, () => []).add(entry);
    }
    final days = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: days.length,
      itemBuilder: (context, index) {
        final day = days[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 5),
              child: Text(
                '${day.year}年${formatDate(day)} · ${_weekday(day)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 4,
                  horizontal: 12,
                ),
                child: Column(
                  children: [
                    for (final entry in grouped[day]!)
                      EntryTile(
                        entry: entry,
                        state: state,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => EntryScreen(entry: entry),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _weekday(DateTime date) =>
      const ['一', '二', '三', '四', '五', '六', '日'][date.weekday - 1];
}
