/// A failure while talking to a chain or building a transaction. [code] is stable and mapped to
/// user-facing text in the UI; [detail] is for logs and never contains key material.
class ChainException implements Exception {
  const ChainException(this.code, [this.detail]);

  final String code;
  final String? detail;

  @override
  String toString() => detail == null
      ? 'ChainException($code)'
      : 'ChainException($code: $detail)';
}

/// The signed transaction was handed to the network, but no answer came back. It may or may not
/// have been accepted, so it must never be reported as failed or sent again without a warning.
class BroadcastUnknown implements Exception {
  const BroadcastUnknown(this.hash);

  /// Computed on the phone from the signed transaction.
  final String hash;

  @override
  String toString() => 'BroadcastUnknown($hash)';
}
