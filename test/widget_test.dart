import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_accounting/amount_calculator.dart';
import 'package:local_accounting/data/database.dart';
import 'package:local_accounting/main.dart';
import 'package:local_accounting/models.dart';
import 'package:local_accounting/screens/entry_screen.dart';
import 'package:local_accounting/screens/settings_screen.dart';
import 'package:local_accounting/screens/statistics_screen.dart';
import 'package:local_accounting/state/account_privacy.dart';
import 'package:local_accounting/state/app_state.dart';

void main() {
  test('金额计算遵循四则运算优先级并在最后精确舍入', () {
    expect(evaluateAmount('12.5+3×4'), 2450);
    expect(evaluateAmount('0.01÷2'), 1);
    expect(evaluateAmount('1÷3×3'), 100);
    expect(evaluateAmount('1−2+3'), 200);
    expect(evaluateAmount('1÷0'), isNull);
    expect(evaluateAmount('1+'), isNull);
    expect(evaluateAmount('9999999999.99+0.01'), isNull);
  });

  testWidgets('窄屏记账页按组选择细分分类、复用备注并计算金额', (tester) async {
    await tester.binding.setSurfaceSize(const Size(393, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _openLedger(tester);
    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, '餐饮'), findsNothing);
    await tester.tap(find.text('餐饮'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '午餐'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('备注'));
    await tester.pumpAndSettle();
    expect(find.text('常用备注'), findsOneWidget);
    expect(find.text('测试工资'), findsNothing);
    await tester.tap(find.widgetWithText(ActionChip, '测试午餐'));
    await tester.pumpAndSettle();
    expect(find.text('测试午餐'), findsOneWidget);
    await tester.tap(find.text('¥ 0.00'));
    await tester.pumpAndSettle();
    for (final key in ['1', '2', '+', '3', '×', '2', '=']) {
      await tester.tap(find.text(key));
      await tester.pump();
    }
    expect(find.text('¥ 18.00'), findsOneWidget);
    expect(find.text('保存账单'), findsOneWidget);
    expect(find.byType(EntryScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('密码保护会隐藏账户余额并在离开账户栏后锁定', (tester) async {
    var credential = '';
    final privacy = AccountPrivacy((value) async => credential = value);
    await tester.runAsync(() async {
      expect(await privacy.setPin('', '123456'), isNull);
      expect(credential, isNot(contains('123456')));
      expect(credential, startsWith('pbkdf2-120000:'));
      expect(await privacy.unlock('654321'), '密码错误');
    expect(privacy.locked, isTrue);
      expect(await privacy.unlock('123456'), isNull);
    });
    await _openLedger(tester, privacy: privacy);
    await tester.tap(find.text('账户'));
    await tester.pumpAndSettle();
    expect(find.text('总资产'), findsOneWidget);
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('账户'));
    await tester.pumpAndSettle();
    expect(find.text('总资产'), findsNothing);
    expect(find.text('解锁账户'), findsOneWidget);
  });

  testWidgets('长按拖动会保存分类顺序', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final state = AppState(database);
    await tester.runAsync(() => state.load());
    await tester.pumpWidget(
      MaterialApp(home: CategoryManagementScreen(state: state)),
    );
    await tester.pumpAndSettle();
    final roots = state.categories
        .where(
          (category) =>
              category.type == EntryType.expense && category.parentId == null,
        )
        .toList();
    final first = find.text(roots[0].name);
    final second = find.text(roots[1].name);
    final from = tester.getCenter(second);
    final to = tester.getCenter(first);
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(to + const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      state.categories
          .where(
            (category) =>
                category.type == EntryType.expense && category.parentId == null,
          )
          .first
          .id,
      roots[1].id,
    );
    final children = state.categories
        .where((category) => category.parentId == roots[1].id)
        .toList();
    final childDrag = await tester.startGesture(
      tester.getCenter(find.text(children[1].name)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await childDrag.moveTo(
      tester.getCenter(find.text(children[0].name)) + const Offset(0, 10),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await childDrag.up();
    await tester.pumpAndSettle();
    final persisted = await tester.runAsync(database.getCategories);
    expect(
      persisted!.firstWhere((category) => category.parentId == roots[1].id).id,
      children[1].id,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('搜索类别、备注和金额，收支筛选同步更新笔数与合计', (tester) async {
    await _openLedger(tester);
    await tester.tap(find.byTooltip('搜索账单'));
    await tester.pumpAndSettle();

    final search = find.byType(TextField);
    await tester.enterText(search, '餐饮');
    await tester.pumpAndSettle();
    expect(find.text('共 3 笔'), findsOneWidget);
    expect(find.text('合计 ¥ 46.00'), findsOneWidget);
    await tester.enterText(search, '测试午餐');
    await tester.pumpAndSettle();
    expect(find.text('共 1 笔'), findsOneWidget);
    await tester.enterText(search, '￥12.00');
    await tester.pumpAndSettle();
    expect(find.text('共 2 笔'), findsOneWidget);
    expect(find.text('合计 ¥ 24.00'), findsOneWidget);
    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('收入').last);
    await tester.pumpAndSettle();
    expect(find.text('共 1 笔'), findsOneWidget);
    expect(find.text('合计 ¥ 12.00'), findsOneWidget);
    expect(find.textContaining('测试工资'), findsOneWidget);
  });

  testWidgets('日期搜索包含结束日全天，也可清除日期限制', (tester) async {
    await _openLedger(tester);
    await tester.tap(find.byTooltip('搜索账单'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部时间'));
    await tester.pumpAndSettle();
    final picker = find.byType(DateRangePickerDialog);
    final localizations = MaterialLocalizations.of(tester.element(picker));
    await tester.tap(find.byTooltip(localizations.inputDateModeButtonLabel));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: picker,
      matching: find.byType(TextField),
    );
    final date = localizations.formatCompactDate(DateTime(2026, 12, 13));
    await tester.enterText(fields.at(0), date);
    await tester.enterText(fields.at(1), date);
    await tester.tap(find.text(localizations.okButtonLabel));
    await tester.pumpAndSettle();
    expect(find.text('共 1 笔'), findsOneWidget);
    expect(find.textContaining('测试午餐'), findsOneWidget);
    await tester.tap(find.byTooltip('清除日期筛选'));
    await tester.pumpAndSettle();
    expect(find.text('共 4 笔'), findsOneWidget);
  });

  testWidgets('首页收入支出和统计分类进入对应期间的明细', (tester) async {
    await _openLedger(tester);
    await tester.tap(find.text('收入'));
    await tester.pumpAndSettle();
    expect(find.text('本月收入明细'), findsOneWidget);
    expect(find.text('合计 ¥ 12.00'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('支出'));
    await tester.pumpAndSettle();
    expect(find.text('本月支出明细'), findsOneWidget);
    expect(find.text('共 1 笔'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    final ranking = find.textContaining('较上月减少');
    await tester.ensureVisible(ranking);
    expect(find.text('较上月减少 ¥ 8.00'), findsOneWidget);
    final dining = find.ancestor(of: ranking, matching: find.byType(InkWell));
    await tester.ensureVisible(dining);
    await tester.pumpAndSettle();
    await tester.tap(dining);
    await tester.pumpAndSettle();
    expect(find.text('2026年12月 餐饮 · 支出明细'), findsOneWidget);
    expect(find.textContaining('测试午餐'), findsOneWidget);
    expect(find.textContaining('上月午餐'), findsNothing);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    final salary = find.widgetWithText(InkWell, '工资');
    await tester.ensureVisible(salary);
    await tester.pumpAndSettle();
    await tester.tap(salary);
    await tester.pumpAndSettle();
    expect(find.text('2026年12月 工资 · 收入明细'), findsOneWidget);
    expect(find.textContaining('测试工资'), findsOneWidget);
  });

  testWidgets('滑动切换主页面和统计期间，年排行按上一年比较', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 950));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _openLedger(tester);
    final pages = find.byType(PageView);
    await tester.drag(pages, const Offset(-620, 0));
    await tester.pumpAndSettle();
    final navigation = find.byType(NavigationBar);
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 1);

    final month = find.descendant(
      of: find.byType(StatisticsScreen),
      matching: find.text('2026年12月'),
    );
    await tester.drag(month, const Offset(140, 0));
    await tester.pumpAndSettle();
    expect(find.text('2026年11月'), findsOneWidget);
    await tester.tap(find.text('按年'));
    await tester.pumpAndSettle();
    final change = find.text('较上年增加 ¥ 18.00');
    await tester.ensureVisible(change);
    await tester.pumpAndSettle();
    expect(change, findsOneWidget);
    await tester.ensureVisible(find.text('2026年'));
    await tester.pumpAndSettle();
    await tester.drag(find.text('2026年'), const Offset(140, 0));
    await tester.pumpAndSettle();
    expect(find.text('2025年'), findsOneWidget);

    await tester.drag(pages, const Offset(-620, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 2);
    await tester.drag(pages, const Offset(-620, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 3);
    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    expect(find.text('年度收入'), findsOneWidget);
  });

  testWidgets('桌面窗口可以打开年度统计', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final state = AppState(database)..isLoading = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appStateProvider.overrideWith((ref) => state)],
        child: const AccountingApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('按年'));
    await tester.pumpAndSettle();

    expect(find.text('年度收入'), findsOneWidget);
    expect(find.text('年度支出'), findsOneWidget);
    expect(find.text('每月收支'), findsOneWidget);
  });
}

Future<void> _openLedger(WidgetTester tester, {AccountPrivacy? privacy}) async {
  final database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final state = AppState(database)
    ..isLoading = false
    ..selectedMonth = DateTime(2026, 12)
    ..categories = [
      const Category(id: 1, name: '餐饮', icon: '🍴', type: EntryType.expense),
      const Category(
        id: 2,
        name: '午餐',
        icon: '🍜',
        type: EntryType.expense,
        parentId: 1,
      ),
      const Category(id: 3, name: '工资', icon: '💰', type: EntryType.income),
    ]
    ..entries = [
      LedgerEntry(
        id: 1,
        type: EntryType.expense,
        amount: 1200,
        date: DateTime(2026, 12, 13, 23, 59),
        accountId: 1,
        categoryId: 2,
        note: '测试午餐',
      ),
      LedgerEntry(
        id: 2,
        type: EntryType.income,
        amount: 1200,
        date: DateTime(2026, 12, 12),
        accountId: 1,
        categoryId: 3,
        note: '测试工资',
      ),
      LedgerEntry(
        id: 3,
        type: EntryType.expense,
        amount: 2000,
        date: DateTime(2026, 11, 20),
        accountId: 1,
        categoryId: 2,
        note: '上月午餐',
      ),
      LedgerEntry(
        id: 4,
        type: EntryType.expense,
        amount: 1400,
        date: DateTime(2025, 12, 20),
        accountId: 1,
        categoryId: 2,
      ),
    ];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStateProvider.overrideWith((ref) => state),
        if (privacy != null)
          accountPrivacyProvider.overrideWith((ref) => privacy),
      ],
      child: const AccountingApp(),
    ),
  );
  await tester.pumpAndSettle();
}
