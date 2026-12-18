import '../config/assets.dart';
import '../config/constants.dart';
import 'crypto/address_validation.dart';
import 'crypto/amount.dart';

class PaymentRequest {
  const PaymentRequest({
    required this.chain,
    required this.to,
    this.assetId,
    this.amount,
  });
  final Chain chain;
  final String to;
  final AssetId? assetId;

  /// Decimal string in whole units, already validated.
  final String? amount;
}

enum PaymentParseError { unrecognized, wrongNetwork, unsupported }

sealed class PaymentParse {
  const PaymentParse();
}

class PaymentParsed extends PaymentParse {
  const PaymentParsed(this.request);
  final PaymentRequest request;
}

class PaymentRejected extends PaymentParse {
  const PaymentRejected(this.error);
  final PaymentParseError error;
}

final _amountRe = RegExp(r'^\d+(\.\d{1,18})?$');
final _ownLink = RegExp(
  '^(?:${[appScheme, ...legacySchemes].join('|')}):pay\\?(.*)\$',
  caseSensitive: false,
);
final _chainUri = RegExp(
  r'^(ethereum|tron|bitcoin):(?:pay-)?([^@?/]+)(?:@(\d+))?(/[^?]*)?(?:\?(.*))?$',
  caseSensitive: false,
);

const _defaultAsset = {
  Chain.eth: AssetId.ethSepolia,
  Chain.tron: AssetId.trxNile,
  Chain.btc: AssetId.btcTestnet,
};

String buildPaymentLink(AssetId assetId, String to, {String? amount}) {
  final q = Uri(
    queryParameters: {'asset': assetId.code, 'to': to, 'amount': ?amount},
  ).query;
  return '$appScheme:pay?$q';
}

String? _cleanAmount(String? v) {
  if (v == null) return null;
  final s = v.trim().replaceAll(',', '.');
  if (!_amountRe.hasMatch(s)) return null;
  return double.parse(s) > 0 ? s : null;
}

PaymentParse _addressOnly(
  Chain chain,
  String address, {
  AssetId? assetId,
  String? amount,
}) {
  final check = checkAddress(chain, address);
  return switch (check) {
    AddressOk(:final address) => PaymentParsed(
      PaymentRequest(
        chain: chain,
        to: address,
        assetId: assetId,
        amount: amount,
      ),
    ),
    AddressInvalid(error: AddressError.network) => const PaymentRejected(
      PaymentParseError.wrongNetwork,
    ),
    AddressInvalid() => const PaymentRejected(PaymentParseError.unrecognized),
  };
}

final _publicIdRe = RegExp(r'^[A-Za-z0-9_-]{6,64}$');

/// Public id of a MONVEX payment request from a web pay link (`https://…/pay/?id=pr_…`) or a bare
/// `pr_…` id, or null. The request itself is then loaded from the API and checked.
String? parsePaymentRequestId(String raw) {
  final data = raw.trim();
  if (data.startsWith('pr_') && _publicIdRe.hasMatch(data)) return data;
  final uri = Uri.tryParse(data);
  if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
    return null;
  }
  if (!uri.pathSegments.contains('pay')) return null;
  final id = uri.queryParameters['id'];
  return id != null && _publicIdRe.hasMatch(id) ? id : null;
}

/// Parses a scanned or pasted payment request: MONVEX links (`monvex:pay?asset=…&to=…`, legacy
/// `qalqan:`), EIP-681 native transfers, `tron:` and BIP-21 `bitcoin:` URIs, or a bare address.
///
/// Stricter than the legacy parser on purpose: an EIP-681 chain id other than Sepolia is rejected,
/// and EIP-681 function calls (`ethereum:<token>/transfer?address=…`) are rejected instead of
/// treating the token contract as the recipient.
PaymentParse parsePayment(String raw) {
  final data = raw.trim();
  if (data.isEmpty) {
    return const PaymentRejected(PaymentParseError.unrecognized);
  }

  final own = _ownLink.firstMatch(data);
  if (own != null) {
    final q = Uri.splitQueryString(own.group(1) ?? '');
    final assetId = AssetId.parse(q['asset']);
    if (assetId == null) {
      return const PaymentRejected(PaymentParseError.unsupported);
    }
    final asset = assetInfo(assetId);
    return _addressOnly(
      asset.chain,
      q['to'] ?? '',
      assetId: assetId,
      amount: _cleanAmount(q['amount']),
    );
  }

  final uri = _chainUri.firstMatch(data);
  if (uri != null) {
    final scheme = uri.group(1)!.toLowerCase();
    final chain = switch (scheme) {
      'ethereum' => Chain.eth,
      'tron' => Chain.tron,
      _ => Chain.btc,
    };
    if (uri.group(4) != null && uri.group(4)!.length > 1) {
      return const PaymentRejected(PaymentParseError.unsupported);
    }
    final chainId = uri.group(3);
    if (chain == Chain.eth &&
        chainId != null &&
        int.tryParse(chainId) != EthConfig.chainId) {
      return const PaymentRejected(PaymentParseError.wrongNetwork);
    }
    final q = Uri.splitQueryString(uri.group(5) ?? '');
    var amount = _cleanAmount(q['amount']);
    final value = q['value'];
    if (amount == null &&
        chain == Chain.eth &&
        value != null &&
        RegExp(r'^\d+$').hasMatch(value)) {
      amount = _cleanAmount(fromBaseUnits(BigInt.parse(value), 18));
    }
    return _addressOnly(
      chain,
      uri.group(2)!,
      assetId: _defaultAsset[chain],
      amount: amount,
    );
  }

  for (final chain in Chain.values) {
    if (checkAddress(chain, data) is AddressOk) {
      return _addressOnly(chain, data);
    }
  }
  if (RegExp(r'^(bc1|[13])', caseSensitive: false).hasMatch(data)) {
    return const PaymentRejected(PaymentParseError.wrongNetwork);
  }
  return const PaymentRejected(PaymentParseError.unrecognized);
}
