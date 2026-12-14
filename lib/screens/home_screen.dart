import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../utils.dart';
import '../widgets/entry_tile.dart';
import 'entry_search_screen.dart';
import 'entry_screen.dart';
import 'ledger_list_screen.dart';
import 'statistics_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final grouped = <DateTime, List<LedgerEntry>>{};
    for (final entry in state.monthEntries) {
      final day = DateTime(entry.date.year, entry.date.month, entry.date.day);
      grouped.putIfAbsent(day, () => []).add(entry);
    }
    final days = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          title: const Text(
            '小鸽的账本',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              tooltip: '搜索账单',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EntrySearchScreen()),
              ),
              icon: const Icon(Icons.search),
            ),
            TextButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: state.selectedMonth,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                  helpText: '选择查看月份',
                );
                if (picked != null) state.changeMonth(picked);
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                '${state.selectedMonth.year}年${state.selectedMonth.month}月',
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          sliver: SliverToBoxAdapter(child: _Summary(state: state)),
        ),
        if (days.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyLedger(month: state.selectedMonth),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final day = days[index];
                final dayEntries = grouped[day]!;
                final income = dayEntries
                    .where((entry) => entry.type == EntryType.income)
                    .fold(0, (sum, entry) => sum + entry.amount);
                final expense = dayEntries
                    .where((entry) => entry.type == EntryType.expense)
                    .fold(0, (sum, entry) => sum + entry.amount);
                return _DaySection(
                  day: day,
                  entries: dayEntries,
                  income: income,
                  expense: expense,
                  state: state,
                );
              }, childCount: days.length),
            ),
          ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '本月结余',
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onPrimaryContainer.withValues(alpha: .75),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              formatMoney(state.monthlyBalance),
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: '收入',
                    value: state.monthlyIncome,
                    color: const Color(0xFF247A5D),
                    onTap: () => _showEntries(context, state, EntryType.income),
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: '支出',
                    value: state.monthlyExpense,
                    color: const Color(0xFFC65750),
                    onTap: () =>
                        _showEntries(context, state, EntryType.expense),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const StatisticsScreen(budgetOnly: true),
                ),
              ),
              icon: const Icon(Icons.track_changes),
              label: Text(
                state.currentBudget == null
                    ? '设置本月预算'
                    : '${state.monthlyExpense > state.currentBudget!.amount ? '预算超支' : '预算剩余'} ${formatMoney((state.currentBudget!.amount - state.monthlyExpense).abs())}',
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEntries(BuildContext context, AppState state, EntryType type) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LedgerListScreen(
          title: '本月${type.label}明细',
          period: state.selectedMonth,
          type: type,
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });
  final String label;
  final int value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
                fontSize: 12,
              ),
            ),
            const Icon(Icons.chevron_right, size: 16),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          formatMoney(value),
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ],
    ),
  );
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    required this.day,
    required this.entries,
    required this.income,
    required this.expense,
    required this.state,
  });
  final DateTime day;
  final List<LedgerEntry> entries;
  final int income;
  final int expense;
  final AppState state;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 5),
        child: Row(
          children: [
            Text(
              '${formatDate(day)} · ${_weekday(day)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            if (income > 0)
              Text(
                '收 ${formatMoney(income)}',
                style: const TextStyle(color: Color(0xFF247A5D), fontSize: 12),
              ),
            if (income > 0 && expense > 0) const SizedBox(width: 8),
            if (expense > 0)
              Text(
                '支 ${formatMoney(expense)}',
                style: const TextStyle(color: Color(0xFFC65750), fontSize: 12),
              ),
          ],
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
          child: Column(
            children: entries
                .map(
                  (entry) => EntryTile(
                    entry: entry,
                    state: state,
                    onTap: () => _edit(context, entry),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    ],
  );

  String _weekday(DateTime date) =>
      const ['一', '二', '三', '四', '五', '六', '日'][date.weekday - 1];

  Future<void> _edit(BuildContext context, LedgerEntry entry) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => EntryScreen(entry: entry)));
  }
}

class _EmptyLedger extends StatelessWidget {
  const _EmptyLedger({required this.month});
  final DateTime month;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🧾', style: TextStyle(fontSize: 54)),
          const SizedBox(height: 12),
          Text(
            '${month.month}月还没有账单',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          const SizedBox(height: 5),
          Text(
            '点击右下角“记一笔”，开始记录今天的生活',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}
