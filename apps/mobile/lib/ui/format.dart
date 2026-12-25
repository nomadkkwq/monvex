import 'package:intl/intl.dart';

import '../config/assets.dart';
import '../config/constants.dart';
import '../core/crypto/amount.dart';

/// Crypto amounts are formatted from base units with exact decimal math.
String formatAmount(BigInt amount, int decimals, {int maxFraction = 6}) {
  final shown = fromBaseUnits(amount, decimals, maxFraction: maxFraction);
  // An amount below the shown precision is small, not zero.
  return shown == '0' && amount > BigInt.zero
      ? '<0.${'0' * (maxFraction - 1)}1'
      : shown;
}

String formatCrypto(BigInt amount, AssetInfo asset, {int maxFraction = 6}) =>
    '${formatAmount(amount, asset.decimals, maxFraction: maxFraction)} ${asset.symbol}';

String formatFiat(double value, Fiat fiat, String locale) {
  final digits = value != 0 && value.abs() < 1 ? 4 : 2;
  try {
    return NumberFormat.currency(
      locale: locale,
      symbol: fiat.sign,
      decimalDigits: digits,
    ).format(value);
  } catch (_) {
    return '${fiat.sign}${value.toStringAsFixed(digits)}';
  }
}

String formatPercent(double value, String locale) {
  final digits = value.toStringAsFixed(2);
  if (double.parse(digits) == 0) return '0%';
  final sign = value > 0 ? '+' : '−';
  try {
    return '$sign${NumberFormat('0.00', locale).format(value.abs())}%';
  } catch (_) {
    return '$sign${value.abs().toStringAsFixed(2)}%';
  }
}

String shortAddress(String address) => address.length <= 16
    ? address
    : '${address.substring(0, 8)}…${address.substring(address.length - 6)}';

String formatDateTime(DateTime t, String locale) {
  try {
    return DateFormat.yMMMd(locale).add_Hm().format(t.toLocal());
  } catch (_) {
    return t
        .toLocal()
        .toIso8601String()
        .substring(0, 16)
        .replaceFirst('T', ' ');
  }
}

String formatDay(DateTime t, String locale) {
  try {
    return DateFormat.yMMMMd(locale).format(t.toLocal());
  } catch (_) {
    return t.toLocal().toIso8601String().substring(0, 10);
  }
}

String formatCountdown(Duration d) {
  final s = d.inSeconds.clamp(0, 99 * 60);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
