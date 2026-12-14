import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:gbk_codec/gbk_codec.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_accounting/data/database.dart';
import 'package:local_accounting/data/ledger_csv.dart';
import 'package:local_accounting/data/legacy_csv_importer.dart';
import 'package:local_accounting/main.dart';
import 'package:local_accounting/models.dart';
import 'package:local_accounting/screens/entry_screen.dart';
import 'package:local_accounting/state/app_state.dart';
import 'package:local_accounting/utils.dart';

void main() {
  testWidgets('应用打开明细，底部可进入统计，首页可打开记账页', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final state = AppState(db)..isLoading = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appStateProvider.overrideWith((ref) => state)],
        child: const AccountingApp(),
      ),
    );
    await tester.pumpAndSettle();

    final navigation = find.byType(NavigationBar);
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 0);
    expect(find.text('本月结余'), findsOneWidget);
    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    expect(find.text('每日收支'), findsOneWidget);
    await tester.tap(find.text('按年'));
    await tester.pumpAndSettle();
    expect(find.text('年度收入'), findsOneWidget);
    expect(find.text('每月收支'), findsOneWidget);
    await tester.tap(find.text('按月'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('明细'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    final entryScreen = find.byType(EntryScreen);
    expect(entryScreen, findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('保存账单'),
      220,
      scrollable: find
          .descendant(of: entryScreen, matching: find.byType(Scrollable))
          .first,
    );
    expect(find.text('保存账单'), findsOneWidget);
  });

  test('金额解析精确到分，并拒绝超出两位的小数', () {
    expect(parseCents('28.10'), 2810);
    expect(parseCents('0.01'), 1);
    expect(parseCents('-2.30', signed: true), -230);
    expect(parseCents('2.301'), isNull);
  });

  test('旧账 CSV 可解码 GBK、逗号和跨行备注', () {
    final source = [
      '日期,收支类型,类别,账户,金额,备注',
      '"2020-01-02 13:14:15",支出,餐饮,现金,18.60,"午餐，',
      '两行备注"',
    ].join('\r\n');
    final bytes = Uint8List.fromList(gbk_bytes.encode(source));

    final file = parseLegacyLedgerCsv('鲨鱼记账明细2020.csv', bytes);

    expect(file.rows, hasLength(1));
    expect(file.firstDate, DateTime(2020, 1, 2, 13, 14, 15));
    expect(file.rows.single.type, EntryType.expense);
    expect(file.rows.single.amount, 1860);
    expect(file.rows.single.note, '午餐，\r\n两行备注');
    expect(
      () => parseLegacyLedgerCsv('乱码.csv', Uint8List.fromList([0xFF])),
      throwsFormatException,
    );
  });

  test('账单、转账、预算和备份在 SQLite 中往返', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final state = AppState(db);
    addTearDown(state.dispose);
    await state.load();
    final source = state.accounts.first;
    final destination = state.accounts[1];
    final lunch = state.categories.firstWhere((item) => item.name == '午餐');
    final salary = state.categories.firstWhere((item) => item.name == '基本工资');
    state.changeMonth(DateTime(2026, 12));
    await state.addEntry(
      LedgerEntry(
        id: 0,
        type: EntryType.income,
        amount: 10000,
        date: DateTime(2026, 12, 1),
        accountId: source.id,
        categoryId: salary.id,
      ),
    );
    await state.addEntry(
      LedgerEntry(
        id: 0,
        type: EntryType.expense,
        amount: 2810,
        date: DateTime(2026, 12, 2),
        accountId: source.id,
        categoryId: lunch.id,
        note: '午餐，"小份"\n🍜',
      ),
    );
    await state.addEntry(
      LedgerEntry(
        id: 0,
        type: EntryType.transfer,
        amount: 2300,
        date: DateTime(2026, 12, 3),
        accountId: source.id,
        toAccountId: destination.id,
      ),
    );
    await state.setBudget(6000);
    await state.setBudget(2000, categoryId: lunch.parentId!);
    expect(state.monthlyIncome, 10000);
    expect(state.monthlyExpense, 2810);
    expect(state.accountBalance(source), 4890);
    expect(state.accountBalance(destination), 2300);
    expect(state.monthBudgets, hasLength(2));
    final csv = encodeLedgerCsv(
      state.entries,
      state.accounts,
      state.categories,
    );
    expect(csv, startsWith('\uFEFF日期,类型,金额（元）'));
    final importedCsv = parseLegacyLedgerCsv(
      '本账本.csv',
      Uint8List.fromList(utf8.encode(csv)),
    );
    expect(importedCsv.rows, hasLength(3));
    expect(importedCsv.rows.last.type, EntryType.income);
    expect(importedCsv.rows.last.amount, 10000);
    expect(csv, contains('"2026-12-02 00:00","支出","28.10","餐饮","午餐"'));
    expect(csv, contains('"午餐，""小份""\n🍜"'));
    expect(
      csv,
      contains('"转账","23.00","","","${source.name}","${destination.name}"'),
    );
    state.changeMonth(DateTime(2027, 1));
    expect(state.monthEntries, isEmpty);
    expect(state.monthBudgets, isEmpty);

    final backup = jsonDecode(await db.exportJson()) as Map<String, dynamic>;
    final invalid = {
      ...backup,
      'entries': [
        {'id': 12},
      ],
    };
    await expectLater(db.importData(invalid), throwsA(anything));
    expect(await db.getEntries(), hasLength(3));
    final expense = state.entries.firstWhere(
      (entry) => entry.type == EntryType.expense,
    );
    await state.deleteEntry(expense);
    expect(await db.getEntries(), hasLength(2));
    await state.replaceFromBackup(backup);
    expect(
      state.entries
          .singleWhere((entry) => entry.type == EntryType.expense)
          .note,
      '午餐，"小份"\n🍜',
    );
    expect(state.accountBalance(source), 4890);

    final oldFile = LegacyLedgerFile(
      name: '鲨鱼记账明细2020.csv',
      sha256: 'a' * 64,
      rows: [
        LegacyLedgerRow(
          date: DateTime(2020, 1, 2, 13, 14, 15),
          type: EntryType.expense,
          amount: 1860,
          accountName: source.name,
          categoryName: '旧分类',
          note: '旧账备注',
        ),
      ],
    );
    final imported = await state.importLegacyFiles([oldFile, oldFile]);
    expect(imported.importedRows, 1);
    expect(imported.skippedFiles, 1);
    expect(state.entries, hasLength(4));
    expect(state.entries.last.note, '旧账备注');

    final repeated = await state.importLegacyFiles([oldFile]);
    expect(repeated.importedRows, 0);
    expect(repeated.skippedFiles, 1);

    final completeBackup =
        jsonDecode(await db.exportJson()) as Map<String, dynamic>;
    expect(
      AppDatabase.validateBackup(completeBackup)['imported_sources'],
      hasLength(1),
    );
  });
}
