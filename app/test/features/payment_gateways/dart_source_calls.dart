import 'dart:io';

/// Reads Dart source the way the source-scanning tests of the payment features need: the text of a call with its parentheses balanced
/// (strings skipped), the arguments of a call at its own level, and the payment features' files. No Dart parsing beyond that: a call it
/// cannot close is an error, never a silent "nothing found".
///
/// PAYMENT_FEATURES_SRC points at another `lib/src/features` (the red-on-the-parent runs read the files of the parent commit).
final String featuresRoot = Platform.environment['PAYMENT_FEATURES_SRC'] ?? 'lib/src/features';

/// The folders of the payment features under [featuresRoot].
const paymentFeatureFolders = ['payment_gateways', 'payment_google_play'];

/// Every `.dart` file of the payment features: forward-slash path (from `features/`) -> source.
Map<String, String> paymentSources() {
  final out = <String, String>{};
  for (final folder in paymentFeatureFolders) {
    final dir = Directory('$featuresRoot/$folder');
    if (!dir.existsSync()) continue;
    for (final f in dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final path = f.path.replaceAll(r'\', '/');
      out[path.substring(path.indexOf('features/'))] = f.readAsStringSync();
    }
  }
  return out;
}

/// Index of the bracket that closes the one at [open]; quotes (and what is escaped in them) are skipped.
int closingBracket(String s, int open) {
  var depth = 0;
  var quote = '';
  for (var i = open; i < s.length; i++) {
    final c = s[i];
    if (quote.isNotEmpty) {
      if (c == r'\') {
        i++;
      } else if (c == quote) {
        quote = '';
      }
      continue;
    }
    if (c == "'" || c == '"') {
      quote = c;
    } else if (c == '(' || c == '[' || c == '{') {
      depth++;
    } else if (c == ')' || c == ']' || c == '}') {
      depth--;
      if (depth == 0) return i;
    }
  }
  throw StateError('a call is not closed: ${s.substring(open, open + 60 > s.length ? s.length : open + 60)}');
}

/// The text of every call whose callee matches [callee] (a pattern that ends with the opening parenthesis) in [source], first to last.
List<String> callsMatching(String source, RegExp callee) {
  final out = <String>[];
  var from = 0;
  while (true) {
    final m = callee.allMatches(source, from).firstOrNull;
    if (m == null) return out;
    final end = closingBracket(source, m.end - 1);
    out.add(source.substring(m.start, end + 1));
    from = end + 1;
  }
}

/// The text of every call of [callee] (written with its opening parenthesis, e.g. `PublicIdView(`) in [source]; `MyPublicIdView(` is
/// another callee.
List<String> callsTo(String source, String callee) {
  assert(callee.endsWith('('));
  return callsMatching(source, RegExp('(?<![\\w\$.])${RegExp.escape(callee)}'));
}

/// The arguments of [call] split at the commas of its own level, as written (untrimmed).
List<String> topLevelArguments(String call) {
  final inner = call.substring(call.indexOf('(') + 1, call.length - 1);
  final parts = <String>[];
  var depth = 0;
  var quote = '';
  var start = 0;
  for (var i = 0; i < inner.length; i++) {
    final c = inner[i];
    if (quote.isNotEmpty) {
      if (c == r'\') {
        i++;
      } else if (c == quote) {
        quote = '';
      }
      continue;
    }
    if (c == "'" || c == '"') {
      quote = c;
    } else if (c == '(' || c == '[' || c == '{') {
      depth++;
    } else if (c == ')' || c == ']' || c == '}') {
      depth--;
    } else if (c == ',' && depth == 0) {
      parts.add(inner.substring(start, i));
      start = i + 1;
    }
  }
  final last = inner.substring(start);
  if (last.trim().isNotEmpty) parts.add(last);

  return parts;
}

/// The named arguments of [call] as written: `plainColor: X` -> {plainColor: X}.
Map<String, String> namedArguments(String call) {
  final out = <String, String>{};
  for (final part in topLevelArguments(call)) {
    final m = RegExp(r'^\s*(\w+)\s*:\s*([\s\S]*?)\s*$').firstMatch(part);
    if (m != null) out[m.group(1)!] = m.group(2)!;
  }
  return out;
}

/// 1-based line of [needle]'s first occurrence in [source].
int lineOf(String source, String needle) => '\n'.allMatches(source.substring(0, source.indexOf(needle))).length + 1;
