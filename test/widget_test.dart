import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_accounting/data/database.dart';
import 'package:local_accounting/main.dart';
import 'package:local_accounting/state/app_state.dart';

void main() {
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
