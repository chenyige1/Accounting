import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_accounting/data/database.dart';
import 'package:local_accounting/main.dart';
import 'package:local_accounting/models.dart';
import 'package:local_accounting/screens/accounts_screen.dart';
import 'package:local_accounting/screens/entry_screen.dart';
import 'package:local_accounting/screens/settings_screen.dart';
import 'package:local_accounting/state/app_state.dart';

void main() {
  testWidgets('账户页面可隐藏并恢复资产余额', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final state = AppState(database)
      ..isLoading = false
      ..accounts = const [
        Account(id: 1, name: '演示账户', icon: '💳', openingBalance: 123450),
      ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appStateProvider.overrideWith((ref) => state)],
        child: const MaterialApp(home: AccountsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('¥ 1,234.50'), findsNWidgets(2));
    await tester.tap(find.byTooltip('隐藏余额'));
    await tester.pumpAndSettle();
    expect(find.text('¥ ••••••'), findsNWidgets(2));
    await tester.tap(find.byTooltip('显示余额'));
    await tester.pumpAndSettle();
    expect(find.text('¥ 1,234.50'), findsNWidgets(2));
  });

  testWidgets('记账数字面板可重复展开和收起', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final state = AppState(database)
      ..isLoading = false
      ..accounts = const [
        Account(id: 1, name: '演示账户', icon: '💳', openingBalance: 0),
      ]
      ..categories = const [
        Category(id: 1, name: '餐饮', icon: '🍜', type: EntryType.expense),
      ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appStateProvider.overrideWith((ref) => state)],
        child: const MaterialApp(home: EntryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('¥ 0.00'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('收起数字键盘'), findsOneWidget);
    await tester.tap(find.byTooltip('收起数字键盘'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('收起数字键盘'), findsNothing);
    await tester.tap(find.text('¥ 0.00'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('收起数字键盘'), findsOneWidget);
  });

  testWidgets('自定义 Emoji 在分类图标选择器转场后打开输入键盘', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final state = AppState(database)
      ..isLoading = false
      ..categories = const [
        Category(id: 1, name: '其他支出', icon: '📦', type: EntryType.expense),
      ];
    await tester.pumpWidget(
      MaterialApp(home: CategoryManagementScreen(state: state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('更换图标'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('自定义 Emoji'));
    await tester.pump();
    expect(find.text('自定义 Emoji'), findsNWidgets(2));
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.testTextInput.isVisible, isTrue);
  });
}
