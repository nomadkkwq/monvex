import 'dart:math';
import 'dart:typed_data';

final _hex = RegExp(r'^[0-9a-fA-F]*$');

Uint8List hexToBytes(String input) {
  final hex = input.startsWith('0x') || input.startsWith('0X')
      ? input.substring(2)
      : input;
  if (hex.length.isOdd || !_hex.hasMatch(hex)) {
    throw const FormatException('Invalid hex string');
  }
  final out = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

String bytesToHex(List<int> bytes, {bool prefix = false}) {
  final sb = StringBuffer(prefix ? '0x' : '');
  for (final b in bytes) {
    sb.write((b & 0xff).toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

/// Compares without an early exit, so the time taken does not reveal where inputs differ.
bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

Random? _secure;

/// Bytes from the operating system CSPRNG. Throws [UnsupportedError] when none is available,
/// which stops wallet creation instead of falling back to a weak generator.
Uint8List secureRandomBytes(int length) {
  final rng = _secure ??= Random.secure();
  return Uint8List.fromList(
    List<int>.generate(length, (_) => rng.nextInt(256)),
  );
}

int secureRandomInt(int max) => (_secure ??= Random.secure()).nextInt(max);

/// Best-effort zeroing of a buffer that held secret material. Dart may keep other copies (for example
/// strings or GC-moved objects); this limits exposure but is not a guarantee.
void wipe(List<int> bytes) {
  for (var i = 0; i < bytes.length; i++) {
    bytes[i] = 0;
  }
}

BigInt bytesToBigInt(List<int> bytes) {
  var result = BigInt.zero;
  for (final b in bytes) {
    result = (result << 8) | BigInt.from(b & 0xff);
  }
  return result;
}

/// Minimal big-endian encoding; zero becomes an empty list unless [length] is given.
Uint8List bigIntToBytes(BigInt value, {int? length}) {
  if (value.isNegative) {
    throw ArgumentError.value(value, 'value', 'must be non-negative');
  }
  var hex = value == BigInt.zero ? '' : value.toRadixString(16);
  if (hex.length.isOdd) hex = '0$hex';
  final raw = hexToBytes(hex);
  if (length == null) return raw;
  if (raw.length > length) {
    throw ArgumentError.value(value, 'value', 'does not fit in $length bytes');
  }
  return Uint8List(length)..setRange(length - raw.length, length, raw);
}

Uint8List concatBytes(List<List<int>> parts) {
  final out = BytesBuilder(copy: false);
  for (final p in parts) {
    out.add(p);
  }
  return out.toBytes();
}
