import '../../config/constants.dart';

const _commonPins = {
  '123123',
  '121212',
  '112233',
  '102030',
  '123321',
  '111222',
  '000111',
  '696969',
  '520520',
};

bool isWellFormedPin(String pin) =>
    pin.length == SecurityConfig.pinLength && RegExp(r'^\d+$').hasMatch(pin);

/// Same rules as the legacy app: one repeated digit, a straight run up or down, or a common PIN.
bool isWeakPin(String pin) {
  if (!isWellFormedPin(pin)) return true;
  if (_commonPins.contains(pin)) return true;
  final d = pin.codeUnits.map((c) => c - 48).toList();
  if (d.every((x) => x == d.first)) return true;
  bool run(int step) {
    for (var i = 1; i < d.length; i++) {
      if (d[i] - d[i - 1] != step) return false;
    }
    return true;
  }

  return run(1) || run(-1);
}

/// Lock duration after [attempts] consecutive wrong PINs, or null if no lock applies.
Duration? lockoutFor(int attempts) {
  for (final (after, duration) in SecurityConfig.lockouts) {
    if (attempts >= after) return duration;
  }
  return null;
}

/// Wrong PINs left before the first lock, 0 once every further mistake locks.
int attemptsBeforeLock(int attempts) {
  final first = SecurityConfig.lockouts
      .map((l) => l.$1)
      .reduce((a, b) => a < b ? a : b);
  return attempts >= first ? 0 : first - attempts;
}
