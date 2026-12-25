import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../config/app_mode.dart';
import '../crypto/bytes.dart';
import '../net/http.dart';
import '../security/secure_store.dart';
import 'models.dart';

/// An error from the MONVEX API in its standard envelope, or a local NETWORK_ERROR /
/// NOT_CONFIGURED.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.status,
    this.retryable = false,
    this.requestId,
    this.details,
  });

  final String code;
  final String message;
  final int? status;
  final bool retryable;
  final String? requestId;
  final Map<String, dynamic>? details;

  @override
  String toString() => 'ApiException($code, $status, request_id=$requestId)';
}

/// UUID v4 from the OS CSPRNG, for `Idempotency-Key`.
String newIdempotencyKey() {
  final b = secureRandomBytes(16);
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = bytesToHex(b);
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Client for the MONVEX API (`/v1`).
///
/// * Access token in memory only; refresh token in [SecureStore].
/// * One refresh at a time: concurrent 401s wait for the same refresh ("single flight").
/// * Every request carries `X-App-Mode`; writes that move state carry an `Idempotency-Key`.
/// * Never sends key material: the API rejects such fields anyway (`FORBIDDEN_FIELD`).
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.store,
    required this.mode,
    Dio? dio,
  }) : _dio = dio ?? createDio(baseUrl: baseUrl);

  static const _kRefresh = 'monvex.api.refresh.v1';

  final String baseUrl;
  final SecureStore store;

  /// Current app mode, sent as `X-App-Mode`.
  final AppMode Function() mode;
  final Dio _dio;
  String? _access;
  Future<bool>? _refreshing;

  /// Called when the session ends (logout, refresh rejected).
  VoidCallback? onSignedOut;

  bool get configured => baseUrl.isNotEmpty;
  bool get hasSession => _access != null;

  Map<String, Object?> get _device => {
    'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
    'app_version': '1.0.0',
  };

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    bool auth = false,
    String? idempotencyKey,
    bool retried = false,
  }) async {
    if (!configured) {
      throw const ApiException(
        code: 'NOT_CONFIGURED',
        message: 'MONVEX_API_URL is not set for this build',
      );
    }
    try {
      final res = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          headers: {
            'X-App-Mode': mode().wire,
            if (auth && _access != null) 'Authorization': 'Bearer $_access',
            'Idempotency-Key': ?idempotencyKey,
          },
        ),
      );
      final data = res.data;
      return data is Map<String, dynamic> ? data : {'items': data};
    } on DioException catch (e) {
      final error = _toApiException(e);
      if (auth && !retried && error.status == 401 && await _refresh()) {
        return request(
          method,
          path,
          body: body,
          query: query,
          auth: auth,
          idempotencyKey: idempotencyKey,
          retried: true,
        );
      }
      throw error;
    }
  }

  ApiException _toApiException(DioException e) {
    final res = e.response;
    if (res == null) {
      return const ApiException(
        code: 'NETWORK_ERROR',
        message: 'No connection to the MONVEX API',
        retryable: true,
      );
    }
    final envelope = asMap(asMap(res.data)['error']);
    return ApiException(
      code: '${envelope['code'] ?? 'HTTP_${res.statusCode}'}',
      message: '${envelope['message'] ?? 'Request failed'}',
      status: res.statusCode,
      retryable: envelope['retryable'] == true,
      requestId:
          envelope['request_id'] as String? ??
          res.headers.value('x-request-id'),
      details: envelope['details'] is Map<String, dynamic>
          ? envelope['details'] as Map<String, dynamic>
          : null,
    );
  }

  Future<bool> _refresh() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    final token = await store.read(_kRefresh);
    if (token == null) return false;
    try {
      final res = await _dio.post<Object?>(
        '/auth/refresh',
        data: {'refresh_token': token},
      );
      await _accept(TokenPair.fromJson(asMap(res.data)));
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) await _clear();
      return false;
    }
  }

  Future<ApiUser> _accept(TokenPair pair) async {
    _access = pair.accessToken;
    await store.write(_kRefresh, pair.refreshToken);
    return pair.user;
  }

  Future<void> _clear() async {
    _access = null;
    await store.delete(_kRefresh);
    onSignedOut?.call();
  }

  /// Restores a session from the stored refresh token. Null means signed out; an unreachable API
  /// throws, because the session is still there and can be restored later.
  Future<ApiUser?> restore() async {
    if (!configured || await store.read(_kRefresh) == null) return null;
    if (!await _refresh()) {
      if (await store.read(_kRefresh) == null) return null;
      throw const ApiException(
        code: 'NETWORK_ERROR',
        message: 'No connection to the MONVEX API',
        retryable: true,
      );
    }
    return me();
  }

  Future<ApiUser> login(String email, String password) async => _accept(
    TokenPair.fromJson(
      await request(
        'POST',
        '/auth/login',
        body: {'email': email, 'password': password, 'device': _device},
      ),
    ),
  );

  Future<ApiUser> register(
    String email,
    String password, {
    String? displayName,
  }) async => _accept(
    TokenPair.fromJson(
      await request(
        'POST',
        '/auth/register',
        body: {
          'email': email,
          'password': password,
          'display_name': ?displayName,
          'device': _device,
        },
      ),
    ),
  );

  Future<void> logout() async {
    try {
      if (_access != null) await request('POST', '/auth/logout', auth: true);
    } on ApiException {
      // The local session ends either way.
    } finally {
      await _clear();
    }
  }

  Future<ApiUser> me() async =>
      ApiUser.fromJson(await request('GET', '/me', auth: true));

  Future<ApiUser> updateMe({
    String? displayName,
    String? locale,
    String? fiatCurrency,
  }) async => ApiUser.fromJson(
    await request(
      'PATCH',
      '/me',
      auth: true,
      body: {
        'display_name': ?displayName,
        'locale': ?locale,
        'fiat_currency': ?fiatCurrency,
      },
    ),
  );

  Future<Map<String, dynamic>> prices() => request('GET', '/market/prices');

  Future<Map<String, dynamic>> chart(
    String coingeckoId,
    String fiat,
    String range,
  ) => request(
    'GET',
    '/market/charts/$coingeckoId',
    query: {'fiat': fiat, 'range': range},
  );

  Future<List<ApiIntegration>> integrations() async {
    final res = await request('GET', '/system/integrations');
    return [
      for (final i in (res['items'] as List? ?? const []))
        ApiIntegration.fromJson(asMap(i)),
    ];
  }

  Future<List<ApiNotification>> notifications() async {
    final res = await request(
      'GET',
      '/notifications',
      auth: true,
      query: {'limit': 50},
    );
    return [
      for (final n in (res['items'] as List? ?? const []))
        ApiNotification.fromJson(asMap(n)),
    ];
  }

  Future<int> unreadCount() async =>
      ((await request(
                    'GET',
                    '/notifications/unread-count',
                    auth: true,
                  ))['unread']
                  as num? ??
              0)
          .toInt();

  Future<void> markRead(String id) =>
      request('POST', '/notifications/$id/read', auth: true);

  Future<void> markAllRead() =>
      request('POST', '/notifications/read-all', auth: true);

  /// Reports a transaction this device signed and broadcast; the server verifies it on-chain.
  Future<ApiTransaction> reportTransaction({
    required String assetId,
    required String from,
    required String to,
    required BigInt amount,
    required String txHash,
    BigInt? fee,
    String? paymentRequestId,
    required String idempotencyKey,
  }) async => ApiTransaction.fromJson(
    await request(
      'POST',
      '/transactions',
      auth: true,
      idempotencyKey: idempotencyKey,
      body: {
        'asset_id': assetId,
        'direction': 'out',
        'from_address': from,
        'to_address': to,
        'amount': amount.toString(),
        'fee': ?fee?.toString(),
        'tx_hash': txHash,
        'payment_request_id': ?paymentRequestId,
      },
    ),
  );

  Future<List<ApiTransaction>> transactions() async {
    final res = await request(
      'GET',
      '/transactions',
      auth: true,
      query: {'limit': 50},
    );
    return [
      for (final t in (res['items'] as List? ?? const []))
        ApiTransaction.fromJson(asMap(t)),
    ];
  }

  Future<ApiTransaction> transaction(String id) async =>
      ApiTransaction.fromJson(
        await request('GET', '/transactions/$id', auth: true),
      );

  Future<ApiPublicPaymentRequest> publicPaymentRequest(String publicId) async =>
      ApiPublicPaymentRequest.fromJson(
        await request('GET', '/public/payment-requests/$publicId'),
      );

  /// Tells the recipient's request which transaction paid it. Works without an account; the server
  /// checks the hash on the blockchain.
  Future<void> submitPayment(String publicId, String txHash) => request(
    'POST',
    '/public/payment-requests/$publicId/payments',
    body: {'tx_hash': txHash},
  );
}
