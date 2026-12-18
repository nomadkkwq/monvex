/// Hand-written mirrors of the API schemas the app uses (see docs/api/openapi.json).
library;

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

class ApiUser {
  const ApiUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.locale,
    required this.fiatCurrency,
  });

  factory ApiUser.fromJson(Map<String, dynamic> j) => ApiUser(
    id: '${j['id']}',
    email: '${j['email']}',
    displayName: j['display_name'] as String?,
    locale: '${j['locale'] ?? 'en'}',
    fiatCurrency: '${j['fiat_currency'] ?? 'USD'}',
  );

  final String id;
  final String email;
  final String? displayName;
  final String locale;
  final String fiatCurrency;
}

class TokenPair {
  const TokenPair({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });

  factory TokenPair.fromJson(Map<String, dynamic> j) => TokenPair(
    accessToken: '${j['access_token']}',
    refreshToken: '${j['refresh_token']}',
    user: ApiUser.fromJson(j['user'] as Map<String, dynamic>),
  );

  final String accessToken;
  final String refreshToken;
  final ApiUser user;
}

class ApiIntegration {
  const ApiIntegration({
    required this.id,
    required this.name,
    required this.status,
    required this.requiresPartner,
  });

  factory ApiIntegration.fromJson(Map<String, dynamic> j) => ApiIntegration(
    id: '${j['id']}',
    name: '${j['name']}',
    status: '${j['status']}',
    requiresPartner: j['requires_licensed_partner'] == true,
  );

  final String id;
  final String name;

  /// READY, DEMO or NOT_CONFIGURED.
  final String status;
  final bool requiresPartner;
}

class ApiNotification {
  const ApiNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.readAt,
  });

  factory ApiNotification.fromJson(Map<String, dynamic> j) => ApiNotification(
    id: '${j['id']}',
    kind: '${j['kind']}',
    title: '${j['title']}',
    body: '${j['body']}',
    createdAt: _date(j['created_at']) ?? DateTime.now(),
    readAt: _date(j['read_at']),
  );

  final String id;
  final String kind;
  final String title;
  final String body;
  final DateTime createdAt;
  final DateTime? readAt;
}

class ApiTransaction {
  const ApiTransaction({
    required this.id,
    required this.assetId,
    required this.txHash,
    required this.status,
    required this.confirmations,
    required this.requiredConfirmations,
    this.statusReason,
  });

  factory ApiTransaction.fromJson(Map<String, dynamic> j) => ApiTransaction(
    id: '${j['id']}',
    assetId: '${j['asset_id']}',
    txHash: '${j['tx_hash']}',
    status: '${j['status']}',
    confirmations: (j['confirmations'] as num? ?? 0).toInt(),
    requiredConfirmations: (j['required_confirmations'] as num? ?? 0).toInt(),
    statusReason: j['status_reason'] as String?,
  );

  final String id;
  final String assetId;
  final String txHash;

  /// pending, confirmed, failed, dropped or simulated. Never confirmed before on-chain verification.
  final String status;
  final int confirmations;
  final int requiredConfirmations;
  final String? statusReason;
}

class ApiPublicPaymentRequest {
  const ApiPublicPaymentRequest({
    required this.publicId,
    required this.mode,
    required this.assetId,
    required this.receiveAddress,
    required this.amount,
    required this.amountDisplay,
    required this.status,
    required this.expiresAt,
    this.merchantName,
    this.memo,
  });

  factory ApiPublicPaymentRequest.fromJson(Map<String, dynamic> j) =>
      ApiPublicPaymentRequest(
        publicId: '${j['public_id']}',
        mode: '${j['mode']}',
        assetId: '${j['asset_id']}',
        receiveAddress: '${j['receive_address']}',
        amount: BigInt.tryParse('${j['amount']}') ?? BigInt.zero,
        amountDisplay: '${j['amount_display']}',
        status: '${j['status']}',
        expiresAt: _date(j['expires_at']) ?? DateTime.now(),
        merchantName: j['merchant_name'] as String?,
        memo: j['memo'] as String?,
      );

  final String publicId;
  final String mode;
  final String assetId;
  final String receiveAddress;
  final BigInt amount;
  final String amountDisplay;
  final String status;
  final DateTime expiresAt;
  final String? merchantName;
  final String? memo;
}
