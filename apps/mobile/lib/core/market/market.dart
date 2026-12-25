import 'dart:math' as math;

import '../../config/assets.dart';
import '../../config/constants.dart';
import '../crypto/amount.dart';

/// Prices per CoinGecko id and lower-case fiat code.
class PriceBook {
  const PriceBook({
    required this.rates,
    required this.change24h,
    required this.asOf,
    required this.source,
    required this.synthetic,
  });

  /// Response of `GET /v1/market/prices`.
  factory PriceBook.fromApi(Map<String, dynamic> j) {
    final rates = <String, Map<String, double>>{};
    final change = <String, double?>{};
    for (final a
        in (j['assets'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()) {
      final id = '${a['coingecko_id']}';
      rates[id] = (a['prices'] as Map<String, dynamic>? ?? const {}).map(
        (k, v) => MapEntry(k.toLowerCase(), double.tryParse('$v') ?? 0),
      );
      change[id] = double.tryParse('${a['change_24h_pct']}');
    }
    return PriceBook(
      rates: rates,
      change24h: change,
      asOf: DateTime.tryParse('${j['as_of']}') ?? DateTime.now(),
      source: '${j['source'] ?? 'api'}',
      synthetic: j['synthetic'] == true,
    );
  }

  final Map<String, Map<String, double>> rates;
  final Map<String, double?> change24h;
  final DateTime asOf;
  final String source;

  /// Not market data (demo prices). The UI must say so.
  final bool synthetic;

  double? price(AssetId id, Fiat fiat) =>
      rates[assetInfo(id).coingeckoId]?[fiat.code.toLowerCase()];

  double? change(AssetId id) => change24h[assetInfo(id).coingeckoId];

  /// Fiat units per US dollar, derived from the USDT quote as in the legacy app.
  double? usdTo(Fiat fiat) {
    if (fiat == Fiat.usd) return 1;
    final t = rates['tether'];
    final usd = t?['usd'];
    final other = t?[fiat.code.toLowerCase()];
    if (usd == null || usd == 0 || other == null) return null;
    return other / usd;
  }
}

enum ChartRange {
  day('1D'),
  week('1W'),
  month('1M'),
  year('1Y');

  const ChartRange(this.wire);
  final String wire;
}

typedef PricePoint = ({int time, double value});

/// Points in time order, oldest first.
class PriceSeries {
  const PriceSeries(this.points, {this.synthetic = false});

  /// Response of `GET /v1/market/charts/{id}`.
  factory PriceSeries.fromApi(Map<String, dynamic> j) {
    final points = <PricePoint>[];
    for (final p in j['points'] as List? ?? const []) {
      if (p is! List || p.length != 2 || p[0] is! num) continue;
      final v = double.tryParse('${p[1]}');
      if (v != null && v.isFinite) {
        points.add((time: (p[0] as num).toInt(), value: v));
      }
    }
    points.sort((a, b) => a.time.compareTo(b.time));
    return PriceSeries(points, synthetic: j['synthetic'] == true);
  }

  final List<PricePoint> points;

  /// Not market data. The UI must say so.
  final bool synthetic;

  bool get isEmpty => points.length < 2;
}

/// Value of fixed holdings over time: each amount times its price, taken at the moments of the series that
/// starts last. Between two points the earlier price holds; nothing is invented.
PriceSeries combineSeries(List<(double amount, PriceSeries series)> parts) {
  if (parts.isEmpty || parts.any((p) => p.$2.isEmpty)) {
    return const PriceSeries([]);
  }
  final base = parts
      .map((p) => p.$2)
      .reduce((a, b) => b.points.first.time > a.points.first.time ? b : a);
  final at = List.filled(parts.length, 0);
  final out = <PricePoint>[];
  for (final (time: t, value: _) in base.points) {
    var sum = 0.0;
    for (final (i, (amount, series)) in parts.indexed) {
      final pts = series.points;
      while (at[i] + 1 < pts.length && pts[at[i] + 1].time <= t) {
        at[i]++;
      }
      sum += amount * pts[at[i]].value;
    }
    out.add((time: t, value: sum));
  }
  return PriceSeries(out, synthetic: parts.any((p) => p.$2.synthetic));
}

const _demoUsd = {
  'ethereum': 3000.0,
  'tron': 0.25,
  'tether': 1.0,
  'bitcoin': 90000.0,
};
const _demoFx = {
  'usd': 1.0,
  'aed': 3.6725,
  'cny': 7.2,
  'kzt': 510.0,
  'eur': 0.95,
};

/// Fixed demo prices used when the API is not reachable in DEMO mode.
PriceBook demoPrices(DateTime now) => PriceBook(
  rates: {
    for (final e in _demoUsd.entries)
      e.key: {for (final f in _demoFx.entries) f.key: e.value * f.value},
  },
  change24h: const {},
  asOf: now,
  source: 'demo',
  synthetic: true,
);

double _round(double v, int d) {
  final p = math.pow(10, d);
  return (v * p).round() / p;
}

BigInt _toUnits(double amount, int decimals) =>
    toBaseUnits(amount.toStringAsFixed(math.min(decimals, 8)), decimals);

class SwapQuote {
  const SwapQuote({
    required this.from,
    required this.to,
    required this.give,
    required this.fee,
    required this.receive,
    required this.rate,
  });
  final AssetId from;
  final AssetId to;
  final BigInt give;
  final BigInt fee;
  final BigInt receive;
  final double rate;
}

enum QuoteError { noPrice, tooSmall, belowMin, aboveMax, sameAsset }

class QuoteException implements Exception {
  const QuoteException(this.error);
  final QuoteError error;
}

/// DEMO swap: 0.5 % fee taken from the amount given, converted at the USD price ratio.
SwapQuote quoteSwap(AssetId from, AssetId to, BigInt give, PriceBook prices) {
  if (from == to) throw const QuoteException(QuoteError.sameAsset);
  final pFrom = prices.price(from, Fiat.usd);
  final pTo = prices.price(to, Fiat.usd);
  if (pFrom == null || pTo == null || pTo == 0) {
    throw const QuoteException(QuoteError.noPrice);
  }
  final fee =
      give *
      BigInt.from((SwapConfig.demoFeePct * 100).round()) ~/
      BigInt.from(10000);
  final rate = pFrom / pTo;
  final value = toDouble(give - fee, assetInfo(from).decimals) * rate;
  final receive = _toUnits(value, assetInfo(to).decimals);
  if (receive <= BigInt.zero) throw const QuoteException(QuoteError.tooSmall);
  return SwapQuote(
    from: from,
    to: to,
    give: give,
    fee: fee,
    receive: receive,
    rate: rate,
  );
}

class RampQuote {
  const RampQuote({
    required this.buy,
    required this.assetId,
    required this.fiat,
    required this.fiatAmount,
    required this.cryptoAmount,
    required this.rate,
    required this.providerFee,
    required this.networkFee,
    required this.expiresAt,
  });
  final bool buy;
  final AssetId assetId;
  final Fiat fiat;
  final double fiatAmount;
  final BigInt cryptoAmount;
  final double rate;
  final double providerFee;
  final double networkFee;
  final DateTime expiresAt;
}

({double min, double max})? rampLimits(Fiat fiat, PriceBook prices) {
  final k = prices.usdTo(fiat);
  if (k == null) return null;
  return (
    min: _round(RampConfig.minUsd * k, 2),
    max: _round(RampConfig.maxUsd * k, 2),
  );
}

/// DEMO card purchase: 2.5 % provider fee plus a per-network fee, 20–2000 USD, 30 s quote.
RampQuote quoteBuy(
  AssetId id,
  Fiat fiat,
  double fiatAmount,
  PriceBook prices,
  DateTime now,
) {
  final rate = prices.price(id, fiat);
  final k = prices.usdTo(fiat);
  final limits = rampLimits(fiat, prices);
  if (rate == null || rate == 0 || k == null || limits == null) {
    throw const QuoteException(QuoteError.noPrice);
  }
  if (fiatAmount < limits.min) throw const QuoteException(QuoteError.belowMin);
  if (fiatAmount > limits.max) throw const QuoteException(QuoteError.aboveMax);
  final networkFee = _round((RampConfig.networkFeeUsd[id.code] ?? 0) * k, 2);
  final providerFee = _round(fiatAmount * RampConfig.providerFeePct / 100, 2);
  final net = math.max(0.0, fiatAmount - providerFee - networkFee);
  final decimals = math.min(assetInfo(id).decimals, 8);
  final crypto = _toUnits(_round(net / rate, decimals), assetInfo(id).decimals);
  if (crypto <= BigInt.zero) throw const QuoteException(QuoteError.tooSmall);
  return RampQuote(
    buy: true,
    assetId: id,
    fiat: fiat,
    fiatAmount: fiatAmount,
    cryptoAmount: crypto,
    rate: rate,
    providerFee: providerFee,
    networkFee: networkFee,
    expiresAt: now.add(RampConfig.quoteTtl),
  );
}

/// DEMO sale to a card: the same fees and limits applied to the gross fiat value.
RampQuote quoteSell(
  AssetId id,
  Fiat fiat,
  BigInt cryptoAmount,
  PriceBook prices,
  DateTime now,
) {
  final rate = prices.price(id, fiat);
  final k = prices.usdTo(fiat);
  final limits = rampLimits(fiat, prices);
  if (rate == null || k == null || limits == null) {
    throw const QuoteException(QuoteError.noPrice);
  }
  final gross = toDouble(cryptoAmount, assetInfo(id).decimals) * rate;
  if (gross < limits.min) throw const QuoteException(QuoteError.belowMin);
  if (gross > limits.max) throw const QuoteException(QuoteError.aboveMax);
  final networkFee = _round((RampConfig.networkFeeUsd[id.code] ?? 0) * k, 2);
  final providerFee = _round(gross * RampConfig.providerFeePct / 100, 2);
  return RampQuote(
    buy: false,
    assetId: id,
    fiat: fiat,
    fiatAmount: _round(math.max(0, gross - providerFee - networkFee), 2),
    cryptoAmount: cryptoAmount,
    rate: rate,
    providerFee: providerFee,
    networkFee: networkFee,
    expiresAt: now.add(RampConfig.quoteTtl),
  );
}

/// Luhn check for the demo payout card field. The number is never stored or sent.
bool isValidCardNumber(String input) {
  final digits = input.replaceAll(RegExp(r'\s'), '');
  if (!RegExp(r'^\d{12,19}$').hasMatch(digits)) return false;
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    var d = digits.codeUnitAt(digits.length - 1 - i) - 48;
    if (i.isOdd) {
      d *= 2;
      if (d > 9) d -= 9;
    }
    sum += d;
  }
  return sum % 10 == 0;
}
