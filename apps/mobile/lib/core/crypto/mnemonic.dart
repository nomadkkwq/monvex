import 'package:blockchain_utils/blockchain_utils.dart';

import 'bytes.dart';

/// BIP-39 English word list (2048 words) from blockchain_utils.
final List<String> bip39Words = Bip39Languages.english.wordList;
final Set<String> _wordSet = bip39Words.toSet();

/// A new 24-word phrase (256 bits of entropy from the OS CSPRNG), as in the legacy app.
String createMnemonic() {
  final entropy = secureRandomBytes(32);
  try {
    return Bip39MnemonicGenerator().fromEntropy(entropy).toStr();
  } finally {
    wipe(entropy);
  }
}

final _separators = RegExp(r'[\s,;]+');

/// Lower-cases and splits on spaces, commas and semicolons. The English list is ASCII, so the
/// legacy NFKD step is a no-op for any input that can be valid.
List<String> splitWords(String input) => input
    .toLowerCase()
    .split(_separators)
    .map((w) => w.trim())
    .where((w) => w.isNotEmpty)
    .toList();

String normalizeMnemonic(String input) => splitWords(input).join(' ');

bool isBip39Word(String word) => _wordSet.contains(word);

sealed class MnemonicCheck {
  const MnemonicCheck(this.words);
  final List<String> words;
}

class MnemonicOk extends MnemonicCheck {
  const MnemonicOk(super.words);
}

enum MnemonicError { empty, count, word, checksum }

class MnemonicInvalid extends MnemonicCheck {
  const MnemonicInvalid(this.error, super.words, {this.index});
  final MnemonicError error;

  /// Position of the first unknown word when [error] is [MnemonicError.word].
  final int? index;
}

MnemonicCheck checkMnemonic(String input) {
  final words = splitWords(input);
  if (words.isEmpty) return MnemonicInvalid(MnemonicError.empty, words);
  if (words.length != 12 && words.length != 24) {
    return MnemonicInvalid(MnemonicError.count, words);
  }
  final bad = words.indexWhere((w) => !_wordSet.contains(w));
  if (bad >= 0) return MnemonicInvalid(MnemonicError.word, words, index: bad);
  if (!Bip39MnemonicValidator().isValid(Mnemonic.fromList(words))) {
    return MnemonicInvalid(MnemonicError.checksum, words);
  }
  return MnemonicOk(words);
}

List<String> suggestWords(String prefix, {int limit = 4}) {
  final p = prefix.trim().toLowerCase();
  if (p.length < 2 || _wordSet.contains(p)) return const [];
  return bip39Words.where((w) => w.startsWith(p)).take(limit).toList();
}

class VerifyQuestion {
  const VerifyQuestion({
    required this.index,
    required this.options,
    required this.answer,
  });
  final int index;
  final List<String> options;
  final String answer;
}

/// Picks [count] positions and offers each word among two decoys that are not in the phrase.
List<VerifyQuestion> buildVerifyQuestions(
  List<String> words, {
  int count = 3,
  int Function(int max)? randomInt,
}) {
  final rand = randomInt ?? secureRandomInt;
  List<T> shuffle<T>(List<T> list) {
    final out = [...list];
    for (var i = out.length - 1; i > 0; i--) {
      final j = rand(i + 1);
      final t = out[i];
      out[i] = out[j];
      out[j] = t;
    }
    return out;
  }

  final indices = shuffle(
    List<int>.generate(words.length, (i) => i),
  ).take(count).toList()..sort();
  return [
    for (final index in indices)
      () {
        final answer = words[index];
        final decoys = <String>{};
        while (decoys.length < 2) {
          final w = bip39Words[rand(bip39Words.length)];
          if (w != answer && !words.contains(w)) decoys.add(w);
        }
        return VerifyQuestion(
          index: index,
          answer: answer,
          options: shuffle([answer, ...decoys]),
        );
      }(),
  ];
}
