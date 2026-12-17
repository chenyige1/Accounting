import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import '../data/database.dart';
import '../data/ledger_csv.dart';
import '../data/legacy_csv_importer.dart';
import '../models.dart';
import '../state/account_privacy.dart';
import '../state/app_state.dart';
import '../utils.dart';
import '../widgets/account_pin_dialog.dart';
import '../widgets/category_icon.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final privacy = ref.watch(accountPrivacyProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Text('🐦', style: TextStyle(fontSize: 22)),
              ),
              title: const Text(
                '小鸽的账本',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${state.entries.length} 笔账单 · ${state.accounts.length} 个账户',
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _SectionTitle('预算'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.track_changes_outlined),
              title: const Text('本月预算'),
              trailing: Text(
                state.currentBudget == null
                    ? '未设置'
                    : formatMoney(state.currentBudget!.amount),
              ),
              onTap: () => _setBudget(context, state),
            ),
          ),
          const SizedBox(height: 14),
          const _SectionTitle('隐私'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('账户密码'),
              subtitle: Text(privacy.enabled ? '已开启' : '保护账户页及余额'),
              onTap: () async {
                if (!privacy.enabled) {
                  await showAccountPinDialog(
                    context,
                    privacy,
                    AccountPinAction.set,
                  );
                  return;
                }
                final action = await showModalBottomSheet<AccountPinAction>(
                  context: context,
                  builder: (context) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          title: const Text('更改密码'),
                          onTap: () =>
                              Navigator.pop(context, AccountPinAction.change),
                        ),
                        ListTile(
                          title: const Text('关闭密码保护'),
                          onTap: () =>
                              Navigator.pop(context, AccountPinAction.disable),
                        ),
                      ],
                    ),
                  ),
                );
                if (context.mounted && action != null) {
                  await showAccountPinDialog(context, privacy, action);
                }
              },
            ),
          ),
          const SizedBox(height: 14),
          const _SectionTitle('分类与数据'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('分类管理'),
                  trailing: Text('${state.categories.length} 个'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CategoryManagementScreen(state: state),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.file_upload_outlined),
                  title: const Text('导出完整备份 JSON'),
                  onTap: () => _export(context, state, asCsv: false),
                ),
                ListTile(
                  leading: const Icon(Icons.file_download_outlined),
                  title: const Text('恢复完整备份 JSON'),
                  onTap: () => _import(context, state),
                ),
                ListTile(
                  leading: const Icon(Icons.table_view_outlined),
                  title: const Text('导出账单 CSV'),
                  onTap: () => _export(context, state, asCsv: true),
                ),
                ListTile(
                  leading: const Icon(Icons.library_add_outlined),
                  title: const Text('导入旧账 CSV'),
                  subtitle: const Text('支持鲨鱼记账和本账本导出的 CSV'),
                  onTap: () => _importLegacy(context, state),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const _SectionTitle('关于'),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('主题'),
            trailing: DropdownButton<ThemeMode>(
              value: ref.watch(themeProvider),
              items: const [
                DropdownMenuItem(value: ThemeMode.system, child: Text('跟随系统')),
                DropdownMenuItem(value: ThemeMode.light, child: Text('浅色')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('深色')),
              ],
              onChanged: (value) async {
                if (value == null) return;
                ref.read(themeProvider.notifier).state = value;
                await SharedPreferencesAsync().setString('theme', value.name);
              },
            ),
          ),
          Card(
            child: const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('版本'),
              trailing: Text(
                String.fromEnvironment(
                  'FLUTTER_BUILD_NAME',
                  defaultValue: '1.2.1',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _setBudget(BuildContext context, AppState state) async {
    final controller = TextEditingController(
      text: state.currentBudget == null
          ? ''
          : inputAmount(state.currentBudget!.amount),
    );
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('设置本月预算'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: '预算金额（元）'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (result == true) {
      final amount = parseCents(controller.text);
      if (amount != null) {
        await state.setBudget(amount);
      } else if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('请输入有效预算金额')));
      }
    }
    controller.dispose();
  }

  Future<void> _export(
    BuildContext context,
    AppState state, {
    required bool asCsv,
  }) async {
    try {
      final content = asCsv
          ? encodeLedgerCsv(state.entries, state.accounts, state.categories)
          : await state.database.exportJson();
      final name = asCsv ? '小鸽的账单' : '小鸽的账本备份';
      final extension = asCsv ? 'csv' : 'json';
      final directory = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${directory.path}/$name-$timestamp.$extension');
      await file.writeAsString(content);
      await Share.shareXFiles([
        XFile(file.path, mimeType: asCsv ? 'text/csv' : 'application/json'),
      ], subject: name);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('导出失败，请重试')));
    }
  }

  Future<void> _import(BuildContext context, AppState state) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      final path = result?.files.single.path;
      if (path == null) return;
      final data =
          jsonDecode(await File(path).readAsString()) as Map<String, dynamic>;
      final rows = AppDatabase.validateBackup(data);
      if (!context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('恢复备份？'),
          content: Text(
            '此文件有 ${rows['entries']!.length} 笔账单。恢复后会覆盖本机账本，建议先导出本机备份。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认恢复'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      await state.replaceFromBackup(data);
      if (context.mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('备份已恢复')));
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('无法恢复，请检查备份文件')));
    }
  }

  Future<void> _importLegacy(BuildContext context, AppState state) async {
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        allowMultiple: true,
        withData: true,
      );
      if (selection == null || selection.files.isEmpty) return;
      final files = <LegacyLedgerFile>[];
      for (final selected in selection.files) {
        final bytes =
            selected.bytes ??
            (selected.path == null
                ? null
                : await File(selected.path!).readAsBytes());
        if (bytes == null) {
          throw FormatException('无法读取文件 ${selected.name}');
        }
        files.add(parseLegacyLedgerCsv(selected.name, bytes));
      }
      final rows = files.expand((file) => file.rows);
      final income = rows
          .where((row) => row.type == EntryType.income)
          .fold(0, (sum, row) => sum + row.amount);
      final expense = rows
          .where((row) => row.type == EntryType.expense)
          .fold(0, (sum, row) => sum + row.amount);
      final rowCount = files.fold<int>(
        0,
        (sum, file) => sum + file.rows.length,
      );
      final firstDate = files
          .map((file) => file.firstDate)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final lastDate = files
          .map((file) => file.lastDate)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      if (!context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('导入旧账 CSV'),
          content: Text(
            '已读取 ${files.length} 个文件，共 $rowCount 笔账单。\\n'
            '日期：${_shortDate(firstDate)} 至 ${_shortDate(lastDate)}\\n'
            '收入 ${formatMoney(income)} · 支出 ${formatMoney(expense)}\\n\\n'
            '导入会保留已有账本，并跳过内容完全相同的文件。确认后开始导入？',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认导入'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      final result = await state.importLegacyFiles(files);
      if (!context.mounted) return;
      final skipped = result.skippedFiles == 0
          ? ''
          : '，跳过 ${result.skippedFiles} 个重复文件';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已导入 ${result.importedRows} 笔账单$skipped')),
      );
    } catch (error) {
      if (!context.mounted) return;
      final message = error is FormatException
          ? error.message
          : '无法导入 CSV，请检查文件后重试';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String _shortDate(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

class CategoryManagementScreen extends StatefulWidget {
  const CategoryManagementScreen({required this.state, super.key});
  final AppState state;

  @override
  State<CategoryManagementScreen> createState() =>
      _CategoryManagementScreenState();
}

class _CategoryManagementScreenState extends State<CategoryManagementScreen> {
  AppState get state => widget.state;
  bool sorting = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, child) {
      final expense = state.categories
          .where(
            (item) => item.type == EntryType.expense && item.parentId == null,
          )
          .toList();
      final income = state.categories
          .where(
            (item) => item.type == EntryType.income && item.parentId == null,
          )
          .toList();
      return Scaffold(
        appBar: AppBar(
          title: const Text('分类管理'),
          actions: [
            PopupMenuButton<EntryType>(
              tooltip: '新增一级分类',
              icon: const Icon(Icons.add),
              onSelected: (type) => _add(context, type),
              itemBuilder: (_) => const [
                PopupMenuItem(value: EntryType.expense, child: Text('新增支出分类')),
                PopupMenuItem(value: EntryType.income, child: Text('新增收入分类')),
              ],
            ),
          ],
        ),
        body: IgnorePointer(
          ignoring: sorting,
          child: CustomScrollView(
            slivers: [
              for (final (title, categories) in [
                ('支出分类', expense),
                ('收入分类', income),
              ]) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: _CategoryGroup(
                    categories: categories,
                    state: state,
                    onAddChild: (parent) =>
                        _add(context, parent.type, parent: parent),
                    onReorder: _reorder,
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          ),
        ),
      );
    },
  );

  Future<void> _reorder(List<Category> peers, int from, int to) async {
    if (sorting || from == to) return;
    final reordered = [...peers];
    reordered.insert(to, reordered.removeAt(from));
    setState(() => sorting = true);
    try {
      await state.reorderCategories(reordered);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('排序保存失败，请重试')));
      }
    } finally {
      if (mounted) setState(() => sorting = false);
    }
  }

  Future<void> _add(
    BuildContext context,
    EntryType type, {
    Category? parent,
  }) async {
    var name = '';
    var icon =
        parent?.icon ??
        (type == EntryType.expense ? 'material:more' : 'material:income');
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('新增${type.label}分类'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                autofocus: true,
                onChanged: (value) => setState(() => name = value.trim()),
                decoration: const InputDecoration(labelText: '分类名称'),
              ),
              ListTile(
                leading: CategoryIcon(icon),
                title: const Text('选择图标'),
                onTap: () async {
                  final selected = await pickCategoryIcon(context, icon);
                  if (context.mounted && selected != null) {
                    setState(() => icon = selected);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: name.isEmpty
                  ? null
                  : () => Navigator.pop(context, true),
              child: const Text('新增'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      await state.addCategory(name, type, icon, parentId: parent?.id);
    }
  }
}

class _CategoryGroup extends StatelessWidget {
  const _CategoryGroup({
    required this.categories,
    required this.state,
    required this.onAddChild,
    required this.onReorder,
  });
  final List<Category> categories;
  final AppState state;
  final ValueChanged<Category> onAddChild;
  final void Function(List<Category>, int, int) onReorder;
  @override
  Widget build(BuildContext context) => SliverReorderableList(
    itemCount: categories.length,
    // 使用旧回调以兼容项目支持的最低 Flutter 版本。
    // ignore: deprecated_member_use
    onReorder: (from, to) =>
        onReorder(categories, from, to > from ? to - 1 : to),
    itemBuilder: (context, index) {
      final parent = categories[index];
      final children = state.categories
          .where((c) => c.parentId == parent.id)
          .toList();
      return Material(
        key: ValueKey(parent.id),
        color: Theme.of(context).colorScheme.surface,
        child: Column(
          children: [
            _dragTile(context, categories, index),
            if (children.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .45,
                  ),
                  child: ReorderableListView.builder(
                    primary: false,
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    itemCount: children.length,
                    // ignore: deprecated_member_use
                    onReorder: (from, to) =>
                        onReorder(children, from, to > from ? to - 1 : to),
                    itemBuilder: (context, index) => Material(
                      key: ValueKey(children[index].id),
                      color: Theme.of(context).colorScheme.surface,
                      child: _dragTile(context, children, index),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _dragTile(BuildContext context, List<Category> peers, int index) {
    final category = peers[index];
    return ReorderableDelayedDragStartListener(
      index: index,
      enabled: peers.length > 1,
      child: ListTile(
        leading: CategoryIcon(category.icon),
        title: Text(category.name),
        subtitle: category.isArchived ? const Text('已停用') : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (peers.length > 1)
              const Tooltip(message: '长按拖动排序', child: Icon(Icons.drag_handle)),
            PopupMenuButton<String>(
              onSelected: (action) async {
                switch (action) {
                  case 'rename':
                    await _rename(context, state, category);
                  case 'icon':
                    final icon = await pickCategoryIcon(context, category.icon);
                    if (icon != null)
                      await state.editCategory(category, icon: icon);
                  case 'move':
                    await _move(context, category);
                  case 'archive':
                    await state.archiveCategory(category, !category.isArchived);
                  case 'child':
                    onAddChild(category);
                  case 'up':
                    onReorder(peers, index, index - 1);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'rename', child: Text('改名')),
                const PopupMenuItem(value: 'icon', child: Text('更换图标')),
                const PopupMenuItem(value: 'move', child: Text('调整分类层级')),
                PopupMenuItem(
                  value: 'archive',
                  child: Text(category.isArchived ? '启用' : '停用'),
                ),
                if (category.parentId == null)
                  const PopupMenuItem(value: 'child', child: Text('新增细分分类')),
                if (index > 0)
                  const PopupMenuItem(value: 'up', child: Text('上移')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _move(BuildContext context, Category category) async {
    final hasChildren = state.hasSubcategories(category.id);
    final options = hasChildren
        ? <Category>[]
        : state.categoryParentOptions(category);
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('调整分类层级'),
        children: [
          if (hasChildren)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text('请先移动已有的细分分类，再将此分类降为细分。'),
            ),
          if (category.parentId != null)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 0),
              child: const Text('设为一级分类'),
            ),
          for (final parent in options)
            if (parent.id != category.parentId)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, parent.id),
                child: Row(
                  children: [
                    CategoryIcon(parent.icon, size: 18),
                    const SizedBox(width: 8),
                    Flexible(child: Text('移到 ${parent.name} 下')),
                  ],
                ),
              ),
          if (!hasChildren && category.parentId == null && options.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text('目前没有可选的同类型一级分类。'),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (selected == null) return;
    try {
      await state.moveCategory(category.id, selected == 0 ? null : selected);
    } on StateError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('分类移动失败，请重试')));
      }
    }
  }

  Future<void> _rename(
    BuildContext context,
    AppState state,
    Category category,
  ) async {
    var name = category.name;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('修改分类名称'),
        content: TextFormField(
          initialValue: name,
          autofocus: true,
          onChanged: (value) => name = value.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (result == true && name.isNotEmpty) {
      await state.editCategory(category, name: name);
    }
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
