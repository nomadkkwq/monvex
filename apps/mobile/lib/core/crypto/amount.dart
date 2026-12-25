/// Exact decimal ↔ base-unit conversion with [BigInt]. Never use doubles for amounts that are signed.
library;

class AmountException implements Exception {
  const AmountException(this.code);

  /// `format` or `decimals`.
  final String code;

  @override
  String toString() => 'AmountException($code)';
}

final _amountRe = RegExp(r'^\d*\.?\d*$');

BigInt toBaseUnits(String input, int decimals) {
  final s = input.trim().replaceAll(',', '.');
  if (s.isEmpty || s == '.' || !_amountRe.hasMatch(s)) {
    throw const AmountException('format');
  }
  final parts = s.split('.');
  final whole = parts[0].isEmpty ? '0' : parts[0];
  final frac = parts.length > 1 ? parts[1] : '';
  if (frac.length > decimals) throw const AmountException('decimals');
  return BigInt.parse(whole + frac.padRight(decimals, '0'));
}

String fromBaseUnits(BigInt value, int decimals, {int? maxFraction}) {
  final neg = value.isNegative;
  final v = neg ? -value : value;
  final base = BigInt.from(10).pow(decimals);
  final whole = v ~/ base;
  var frac = (v % base).toString().padLeft(decimals, '0');
  frac = frac.substring(
    0,
    maxFraction == null ? decimals : maxFraction.clamp(0, decimals),
  );
  frac = frac.replaceFirst(RegExp(r'0+$'), '');
  final out = frac.isEmpty ? '$whole' : '$whole.$frac';
  return neg ? '-$out' : out;
}

/// For display and fiat estimates only.
double toDouble(BigInt value, int decimals) =>
    double.parse(fromBaseUnits(value, decimals));

BigInt maxSendable(BigInt balance, BigInt fee, {required bool native}) {
  if (!native) return balance;
  final rest = balance - fee;
  return rest > BigInt.zero ? rest : BigInt.zero;
}

/// Keeps digits and one separator, trims to [decimals] fraction digits and drops leading zeros.
String sanitizeAmountInput(String text, int decimals) {
  var s = text.replaceAll(',', '.').replaceAll(RegExp(r'[^\d.]'), '');
  final dot = s.indexOf('.');
  if (dot >= 0) {
    var frac = s.substring(dot + 1).replaceAll('.', '');
    if (frac.length > decimals) frac = frac.substring(0, decimals);
    s = '${s.substring(0, dot + 1)}$frac';
  }
  if (RegExp(r'^0\d').hasMatch(s)) s = s.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  return s;
}
