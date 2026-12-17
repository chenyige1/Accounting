import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/account_privacy.dart';

enum AccountPinAction { unlock, set, change, disable }

Future<void> showAccountPinDialog(
  BuildContext context,
  AccountPrivacy privacy,
  AccountPinAction action,
) => showDialog<void>(
  context: context,
  builder: (context) => _AccountPinDialog(privacy: privacy, action: action),
);

class _AccountPinDialog extends StatefulWidget {
  const _AccountPinDialog({required this.privacy, required this.action});

  final AccountPrivacy privacy;
  final AccountPinAction action;

  @override
  State<_AccountPinDialog> createState() => _AccountPinDialogState();
}

class _AccountPinDialogState extends State<_AccountPinDialog> {
  final _form = GlobalKey<FormState>();
  String current = '';
  String replacement = '';
  bool busy = false;
  String? error;

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    final needsCurrent = action != AccountPinAction.set;
    final needsNew =
        action == AccountPinAction.set || action == AccountPinAction.change;
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(switch (action) {
          AccountPinAction.unlock => '解锁账户',
          AccountPinAction.set => '设置账户密码',
          AccountPinAction.change => '更改账户密码',
          AccountPinAction.disable => '关闭账户密码',
        }),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (needsCurrent)
                _field(
                  action == AccountPinAction.unlock ? '账户密码' : '当前密码',
                  autofocus: true,
                  onChanged: (value) => current = value,
                ),
              if (needsNew) ...[
                if (needsCurrent) const SizedBox(height: 12),
                _field(
                  '新密码（6–12 位数字）',
                  autofocus: !needsCurrent,
                  onChanged: (value) => replacement = value,
                ),
                const SizedBox(height: 12),
                _field('确认新密码', matchesReplacement: true),
              ],
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: busy ? null : _submit,
            child: busy
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 8),
                      Text('处理中…'),
                    ],
                  )
                : Text(switch (action) {
                    AccountPinAction.unlock => '解锁',
                    AccountPinAction.disable => '关闭',
                    _ => '保存',
                  }),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label, {
    bool autofocus = false,
    bool matchesReplacement = false,
    ValueChanged<String>? onChanged,
  }) => TextFormField(
    autofocus: autofocus,
    readOnly: busy,
    obscureText: true,
    enableSuggestions: false,
    autocorrect: false,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(12),
    ],
    decoration: InputDecoration(labelText: label),
    onChanged: onChanged,
    validator: (value) {
      if (value == null || value.length < 6) return '请输入 6–12 位数字';
      if (matchesReplacement && value != replacement) return '两次输入的密码不同';
      return null;
    },
  );

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    String? result;
    try {
      result = widget.action == AccountPinAction.unlock
          ? await widget.privacy.unlock(current)
          : await widget.privacy.setPin(current, replacement);
    } catch (_) {
      result = '暂时无法处理密码，请重试';
    }
    if (!mounted) return;
    if (result == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        busy = false;
        error = result;
      });
    }
  }
}
