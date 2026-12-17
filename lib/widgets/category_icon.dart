import 'package:flutter/material.dart';

const categoryIcons = {
  'material:restaurant': (Icons.restaurant, '餐饮'),
  'material:cafe': (Icons.local_cafe, '咖啡'),
  'material:grocery': (Icons.local_grocery_store, '买菜'),
  'material:shopping': (Icons.shopping_bag_outlined, '购物'),
  'material:clothes': (Icons.checkroom, '服饰'),
  'material:bus': (Icons.directions_bus, '公交'),
  'material:car': (Icons.directions_car, '汽车'),
  'material:bike': (Icons.directions_bike, '骑行'),
  'material:flight': (Icons.flight, '旅行'),
  'material:home': (Icons.home_outlined, '住房'),
  'material:utilities': (Icons.bolt, '水电'),
  'material:phone': (Icons.smartphone, '通讯'),
  'material:medical': (Icons.medical_services_outlined, '医疗'),
  'material:fitness': (Icons.fitness_center, '运动'),
  'material:pet': (Icons.pets, '宠物'),
  'material:education': (Icons.school_outlined, '学习'),
  'material:book': (Icons.menu_book, '书籍'),
  'material:music': (Icons.music_note, '音乐'),
  'material:movie': (Icons.movie_outlined, '电影'),
  'material:game': (Icons.sports_esports_outlined, '游戏'),
  'material:gift': (Icons.card_giftcard, '礼物'),
  'material:family': (Icons.family_restroom, '家庭'),
  'material:tools': (Icons.build_outlined, '维修'),
  'material:work': (Icons.work_outline, '工作'),
  'material:wallet': (Icons.account_balance_wallet_outlined, '钱包'),
  'material:income': (Icons.payments_outlined, '收入'),
  'material:investment': (Icons.trending_up, '投资'),
  'material:savings': (Icons.savings_outlined, '储蓄'),
  'material:refund': (Icons.currency_exchange, '退款'),
  'material:tag': (Icons.sell_outlined, '标签'),
  'material:favorite': (Icons.favorite_border, '收藏'),
  'material:more': (Icons.category_outlined, '其他'),
};

class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.value, {this.size = 22, super.key});

  final String value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = categoryIcons[value]?.$1;
    if (icon != null) return Icon(icon, size: size);
    if (value.startsWith('material:')) {
      return Icon(Icons.category_outlined, size: size);
    }
    return Text(value, style: TextStyle(fontSize: size));
  }
}

Future<String?> pickCategoryIcon(BuildContext context, String current) =>
    _pickCategoryIcon(context, current);

Future<String?> _pickCategoryIcon(BuildContext context, String current) async {
  final selection = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('选择分类图标'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Wrap(
            spacing: 4,
            children: [
              for (final (label, emoji) in [
                ('零食', '🍪'),
                ('水果', '🍎'),
                ('饮料', '🧋'),
                ('服饰', '👕'),
                ('宠物', '🐾'),
                ('旅行', '🧳'),
              ])
                IconButton(
                  tooltip: 'Emoji · $label',
                  onPressed: () => Navigator.pop(context, emoji),
                  icon: CategoryIcon(emoji),
                ),
              for (final item in categoryIcons.entries)
                IconButton(
                  tooltip: item.value.$2,
                  isSelected: item.key == current,
                  selectedIcon: Icon(item.value.$1),
                  icon: Icon(item.value.$1),
                  onPressed: () => Navigator.pop(context, item.key),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, '__custom_emoji__'),
          child: const Text('自定义 Emoji'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
      ],
    ),
  );
  if (!context.mounted || selection != '__custom_emoji__') return selection;
  return _customEmoji(context, current);
}

Future<String?> _customEmoji(BuildContext context, String current) {
  final form = GlobalKey<FormState>();
  final focusNode = FocusNode();
  var emoji = _isEmoji(current) ? current : '';
  final dialog = showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('自定义 Emoji'),
      content: Form(
        key: form,
        child: TextFormField(
          autofocus: false,
          focusNode: focusNode,
          initialValue: emoji,
          maxLength: 1,
          onChanged: (value) => emoji = value.trim(),
          validator: (value) =>
              _isEmoji(value?.trim() ?? '') ? null : '请输入一个 Emoji',
          decoration: const InputDecoration(hintText: '从键盘选择或粘贴 Emoji'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(context, emoji);
          },
          child: const Text('使用'),
        ),
      ],
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (context.mounted) focusNode.requestFocus();
  });
  return dialog.whenComplete(focusNode.dispose);
}

bool _isEmoji(String value) =>
    value.characters.length == 1 &&
    value.runes.any(
      (codePoint) =>
          codePoint == 0x00A9 ||
          codePoint == 0x00AE ||
          codePoint == 0x203C ||
          codePoint == 0x2049 ||
          codePoint == 0x2122 ||
          codePoint == 0x2139 ||
          (codePoint >= 0x2194 && codePoint <= 0x21FF) ||
          (codePoint >= 0x2300 && codePoint <= 0x23FF) ||
          (codePoint >= 0x2600 && codePoint <= 0x27FF) ||
          (codePoint >= 0x1F000 && codePoint <= 0x1FAFF),
    );
