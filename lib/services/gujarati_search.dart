/// Offline Gujarati ↔ English phonetic search helper.
///
/// Allows users to find Gujarati names (e.g. `જયેશ તેજાની`) by typing in
/// English (`jayesh`, `tejani`, `jayesh tejani`) and vice versa, with tolerant
/// handling of common transliteration variants (`ee`/`i`, `oo`/`u`, `aa`/`a`,
/// `sh`/`s`, `w`/`v`, `ph`/`f`, `x`/`ks`, `z`/`j`, medial schwa `a`).
class GujaratiSearch {
  static const Map<String, String> _independentVowels = {
    'અ': 'a',
    'આ': 'aa',
    'ઇ': 'i',
    'ઈ': 'ee',
    'ઉ': 'u',
    'ઊ': 'oo',
    'ઋ': 'ru',
    'એ': 'e',
    'ઍ': 'e',
    'ઐ': 'ai',
    'ઓ': 'o',
    'ઑ': 'o',
    'ઔ': 'au',
  };

  static const Map<String, String> _matras = {
    'ા': 'aa',
    'િ': 'i',
    'ી': 'ee',
    'ુ': 'u',
    'ૂ': 'oo',
    'ૃ': 'ru',
    'ે': 'e',
    'ૅ': 'e',
    'ૈ': 'ai',
    'ો': 'o',
    'ૉ': 'o',
    'ૌ': 'au',
  };

  static const Map<String, String> _consonants = {
    'ક': 'k',
    'ખ': 'kh',
    'ગ': 'g',
    'ઘ': 'gh',
    'ઙ': 'n',
    'ચ': 'ch',
    'છ': 'chh',
    'જ': 'j',
    'ઝ': 'jh',
    'ઞ': 'n',
    'ટ': 't',
    'ઠ': 'th',
    'ડ': 'd',
    'ઢ': 'dh',
    'ણ': 'n',
    'ત': 't',
    'થ': 'th',
    'દ': 'd',
    'ધ': 'dh',
    'ન': 'n',
    'પ': 'p',
    'ફ': 'f',
    'બ': 'b',
    'ભ': 'bh',
    'મ': 'm',
    'ય': 'y',
    'ર': 'r',
    'લ': 'l',
    'ળ': 'l',
    'વ': 'v',
    'શ': 'sh',
    'ષ': 'sh',
    'સ': 's',
    'હ': 'h',
  };

  static const Map<String, String> _digits = {
    '૦': '0',
    '૧': '1',
    '૨': '2',
    '૩': '3',
    '૪': '4',
    '૫': '5',
    '૬': '6',
    '૭': '7',
    '૮': '8',
    '૯': '9',
  };

  static const Set<String> _labials = {'પ', 'ફ', 'બ', 'ભ', 'મ'};
  static const String _halant = '્';
  static const String _anusvara = 'ં';
  static const String _visarga = 'ઃ';
  static const String _chandrabindu = 'ઁ';
  static const String _nukta = '઼';

  /// Converts Gujarati script text into a readable Latin transliteration.
  /// Non-Gujarati characters are preserved as-is.
  static String toLatin(String input) {
    final chars = input.runes.map((r) => String.fromCharCode(r)).toList();
    final out = StringBuffer();

    for (int i = 0; i < chars.length; i++) {
      final ch = chars[i];

      // Handle common conjuncts first: ક્ષ (ksh), જ્ઞ (gy)
      if (i + 2 < chars.length && chars[i + 1] == _halant) {
        final pair = '$ch${chars[i + 1]}${chars[i + 2]}';
        if (pair == 'ક્ષ' || pair == 'જ્ઞ') {
          final base = pair == 'ક્ષ' ? 'ksh' : 'gy';
          final after = i + 3 < chars.length ? chars[i + 3] : null;
          out.write(base);
          if (after != null && _matras.containsKey(after)) {
            out.write(_matras[after]);
            i += 3;
          } else if (after == _halant) {
            i += 3;
          } else if (_shouldAddInherentA(chars, i + 2)) {
            out.write('a');
            i += 2;
          } else {
            i += 2;
          }
          continue;
        }
      }

      if (_digits.containsKey(ch)) {
        out.write(_digits[ch]);
      } else if (_independentVowels.containsKey(ch)) {
        out.write(_independentVowels[ch]);
      } else if (_consonants.containsKey(ch)) {
        out.write(_consonants[ch]);
        final next = i + 1 < chars.length ? chars[i + 1] : null;
        if (next == _nukta) {
          i++;
          final afterNukta = i + 1 < chars.length ? chars[i + 1] : null;
          if (afterNukta != null && _matras.containsKey(afterNukta)) {
            out.write(_matras[afterNukta]);
            i++;
          } else if (afterNukta == _halant) {
            i++;
          } else if (_shouldAddInherentA(chars, i)) {
            out.write('a');
          }
        } else if (next != null && _matras.containsKey(next)) {
          out.write(_matras[next]);
          i++;
        } else if (next == _halant) {
          i++;
        } else if (_shouldAddInherentA(chars, i)) {
          out.write('a');
        }
      } else if (ch == _anusvara || ch == _chandrabindu) {
        final next = i + 1 < chars.length ? chars[i + 1] : null;
        out.write(next != null && _labials.contains(next) ? 'm' : 'n');
      } else if (ch == _visarga) {
        out.write('h');
      } else if (_matras.containsKey(ch)) {
        out.write(_matras[ch]);
      } else if (ch == _halant || ch == _nukta) {
        // Skip standalone combining marks.
      } else {
        out.write(ch);
      }
    }

    return out.toString();
  }

  static bool _shouldAddInherentA(List<String> chars, int index) {
    final next = index + 1 < chars.length ? chars[index + 1] : null;
    if (next == null) return false; // End-of-word schwa deletion (e.g. પટેલ -> patel)
    if (next == _halant || _matras.containsKey(next)) return false;
    // Also skip inherent 'a' if this consonant is followed by whitespace/punctuation.
    if (next.trim().isEmpty || RegExp(r'[.,;:!?/()\-]').hasMatch(next)) {
      return false;
    }
    return true;
  }

  /// Folds Gujarati and English spelling variants into a canonical phonetic key.
  static String normalizePhonetic(String input) {
    var s = toLatin(input).toLowerCase();
    // Normalize common English ↔ Gujarati spelling differences.
    s = s
        .replaceAll('chh', 'ch')
        .replaceAll('ph', 'f')
        .replaceAll('sh', 's')
        .replaceAll('w', 'v')
        .replaceAll('x', 'ks')
        .replaceAll('z', 'j')
        .replaceAll('q', 'k')
        .replaceAll('ck', 'k')
        .replaceAll('ksh', 'ks')
        .replaceAll('gny', 'gn')
        .replaceAll('jny', 'gn')
        .replaceAll('gy', 'gn')
        .replaceAll('jn', 'gn')
        .replaceAll('ou', 'au')
        .replaceAll('ow', 'au')
        .replaceAll('aa', 'a')
        .replaceAll('ee', 'i')
        .replaceAll('ii', 'i')
        .replaceAll('oo', 'u')
        .replaceAll('uu', 'u')
        .replaceAll('ru', 'ri') // e.g., કૃષ્ણ -> krishna / krushna
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    // Collapse repeated consecutive letters (e.g., "ll" -> "l", "tt" -> "t").
    s = s.replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m.group(1)!);
    return s;
  }

  /// Removes non-initial 'a' vowels to match Gujarati medial schwa deletions
  /// (e.g. "ramesabhai" vs "ramesbhai", "dharames" vs "dharmes").
  static String _dropMedialA(String input) {
    if (input.isEmpty) return input;
    final buf = StringBuffer();
    final words = input.split(' ');
    for (int w = 0; w < words.length; w++) {
      if (w > 0) buf.write(' ');
      final word = words[w];
      if (word.isEmpty) continue;
      buf.write(word[0]);
      for (int i = 1; i < word.length; i++) {
        if (word[i] != 'a') buf.write(word[i]);
      }
    }
    return buf.toString();
  }

  static bool _tokenMatches(String normalizedTarget, String rawToken) {
    final lowerTarget = normalizedTarget;
    final qNorm = normalizePhonetic(rawToken);
    if (qNorm.isEmpty) return true;

    if (lowerTarget.contains(qNorm)) return true;

    final targetNoSpace = lowerTarget.replaceAll(' ', '');
    final qNoSpace = qNorm.replaceAll(' ', '');
    if (targetNoSpace.contains(qNoSpace)) return true;

    // For queries of 3+ chars, also allow medial/trailing 'a' differences.
    if (qNoSpace.length >= 3) {
      final tNoA = _dropMedialA(targetNoSpace);
      final qNoA = _dropMedialA(qNoSpace);
      if (tNoA.contains(qNoA)) return true;
    }

    return false;
  }

  /// Returns true if [query] matches any of the [fields], supporting direct
  /// substring search, Gujarati → English, English → Gujarati, and multi-word queries.
  static bool matchesAny(List<String?> fields, String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return true;

    final rawLower = trimmed.toLowerCase();
    final combinedRaw = fields.whereType<String>().join(' ').toLowerCase();
    if (combinedRaw.contains(rawLower)) return true;

    final combinedNorm = normalizePhonetic(combinedRaw);
    final tokens = trimmed.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    return tokens.every((t) => _tokenMatches(combinedNorm, t));
  }
}
