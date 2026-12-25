import 'dart:typed_data';

import 'bytes.dart';

/// Recursive Length Prefix encoding (Ethereum yellow paper, appendix B).
///
/// Items: [Uint8List] (byte string), [BigInt] or [int] (minimal big-endian, zero is empty) and
/// [List] of items.
Uint8List rlpEncode(Object item) {
  if (item is Uint8List) return _encodeBytes(item);
  if (item is BigInt) return _encodeBytes(bigIntToBytes(item));
  if (item is int) return _encodeBytes(bigIntToBytes(BigInt.from(item)));
  if (item is List) {
    final payload = concatBytes([for (final e in item) rlpEncode(e as Object)]);
    return concatBytes([_prefix(0xc0, payload.length), payload]);
  }
  throw ArgumentError.value(item, 'item', 'unsupported RLP item');
}

Uint8List _encodeBytes(Uint8List bytes) {
  if (bytes.length == 1 && bytes[0] < 0x80) return bytes;
  return concatBytes([_prefix(0x80, bytes.length), bytes]);
}

Uint8List _prefix(int offset, int length) {
  if (length <= 55) return Uint8List.fromList([offset + length]);
  final len = bigIntToBytes(BigInt.from(length));
  return concatBytes([
    [offset + 55 + len.length],
    len,
  ]);
}
