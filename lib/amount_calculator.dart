import 'utils.dart';

const amountOperators = ['+', '−', '×', '÷'];
final _operatorPattern = RegExp('[+−×÷]');
final _digit = RegExp(r'^[0-9]$');
final _maxCents = BigInt.from(999999999999);

String appendAmountKey(String expression, String key) {
  if (key == 'AC') return '';
  if (key == '⌫') {
    return expression.isEmpty
        ? ''
        : expression.substring(0, expression.length - 1);
  }
  final operandStart = expression.lastIndexOf(_operatorPattern) + 1;
  final operand = expression.substring(operandStart);
  if (amountOperators.contains(key)) {
    if (expression.isEmpty) return expression;
    if (operand.isEmpty) {
      return expression.substring(0, expression.length - 1) + key;
    }
    return expression.length < 64 ? expression + key : expression;
  }
  if (expression.length >= 63) return expression;
  if (key == '.') {
    if (operand.contains('.')) return expression;
    return expression + (operand.isEmpty ? '0.' : '.');
  }
  if (!_digit.hasMatch(key) || parseCents(operand + key) == null) {
    return expression;
  }
  return operand == '0'
      ? expression.substring(0, operandStart) + key
      : expression + key;
}

int? evaluateAmount(String expression) {
  if (expression.isEmpty || expression.length > 64) return null;
  final operators = _operatorPattern.allMatches(expression).iterator;
  final operands = expression.split(_operatorPattern).map(parseCents).iterator;
  operands.moveNext();
  final first = operands.current;
  if (first == null) return null;

  // 以分为单位保留精确分数，计算完成后仅舍入一次。
  var total = _Fraction(BigInt.zero, BigInt.one);
  var term = _Fraction(BigInt.from(first), BigInt.one);
  final scale = BigInt.from(100);
  while (operators.moveNext() && operands.moveNext()) {
    final next = operands.current;
    if (next == null) return null;
    final cents = BigInt.from(next);
    switch (operators.current.group(0)) {
      case '×':
        term = _Fraction(term.numerator * cents, term.denominator * scale);
      case '÷':
        if (next == 0) return null;
        term = _Fraction(term.numerator * scale, term.denominator * cents);
      case '+':
        total = total.add(term);
        term = _Fraction(cents, BigInt.one);
      case '−':
        total = total.add(term);
        term = _Fraction(-cents, BigInt.one);
    }
  }
  final result = total.add(term);
  if (result.numerator <= BigInt.zero) return null;
  final rounded =
      (result.numerator * BigInt.two + result.denominator) ~/
      (result.denominator * BigInt.two);
  return rounded > BigInt.zero && rounded <= _maxCents ? rounded.toInt() : null;
}

class _Fraction {
  const _Fraction(this.numerator, this.denominator);

  final BigInt numerator;
  final BigInt denominator;

  _Fraction add(_Fraction other) => _Fraction(
    numerator * other.denominator + other.numerator * denominator,
    denominator * other.denominator,
  );
}
