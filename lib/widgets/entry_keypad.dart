import 'package:flutter/material.dart';

class EntryKeypad extends StatelessWidget {
  const EntryKeypad({required this.onKey, required this.keyHeight, super.key});

  final ValueChanged<String>? onKey;
  final double keyHeight;

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['7', '8', '9', '÷', 'AC'],
      ['4', '5', '6', '×', '⌫'],
      ['1', '2', '3', '−', '='],
      ['0', '.', '+'],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows)
          Row(
            children: [
              for (final key in row)
                Expanded(
                  flex: key == '0' ? 3 : 1,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size(0, keyHeight),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: onKey == null ? null : () => onKey!(key),
                      child: Text(key, style: const TextStyle(fontSize: 18)),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
