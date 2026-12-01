/// The word counting itself. Both the single-core and the parallel version
/// call these same functions, so they always do exactly the same work.
library;

import 'dart:convert';
import 'dart:io';

/// A word is a run of letters, and can include apostrophes ("don't").
final RegExp _wordPattern = RegExp(r"[a-z]+(?:'[a-z]+)*");

String readText(String path) =>
    utf8.decode(File(path).readAsBytesSync(), allowMalformed: true);

void addWordCounts(Map<String, int> counts, String text) {
  for (final match in _wordPattern.allMatches(text.toLowerCase())) {
    final word = match[0]!;
    // Null safety: counts[word] is null if we haven't seen the word yet,
    // so Dart makes us say what to use instead (0).
    counts[word] = (counts[word] ?? 0) + 1;
  }
}

Map<String, int> countFiles(List<String> paths) {
  final counts = <String, int>{};
  for (final path in paths) {
    addWordCounts(counts, readText(path));
  }
  return counts;
}

void mergeInto(Map<String, int> target, Map<String, int> source) {
  source.forEach((word, count) {
    target.update(word, (existing) => existing + count, ifAbsent: () => count);
  });
}

/// The [n] most common words as (word, count) pairs. Ties go alphabetically.
List<(String, int)> topWords(Map<String, int> counts, int n) {
  final entries = [for (final e in counts.entries) (e.key, e.value)];
  entries.sort((a, b) {
    final (wordA, countA) = a;
    final (wordB, countB) = b;
    return countA != countB ? countB.compareTo(countA) : wordA.compareTo(wordB);
  });
  return entries.take(n).toList();
}

bool sameCounts(Map<String, int> a, Map<String, int> b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

int totalWords(Map<String, int> counts) =>
    counts.values.fold<int>(0, (sum, count) => sum + count);
