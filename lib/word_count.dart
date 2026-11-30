/// Core word-counting logic used by both the sequential and the parallel
/// (isolate) versions. Keeping it in one place means the two versions do
/// exactly the same work, so any difference in run time comes from how the
/// work is scheduled, not from what the work is.
library;

import 'dart:convert';
import 'dart:io';

/// A "word" is a run of letters, optionally joined by apostrophes,
/// so "don't" and "o'clock" each count as one word.
final RegExp _wordPattern = RegExp(r"[a-z]+(?:'[a-z]+)*");

/// Reads a text file. Malformed UTF-8 bytes are replaced instead of crashing,
/// so the tool works on messy real-world text files too.
String readText(String path) =>
    utf8.decode(File(path).readAsBytesSync(), allowMalformed: true);

/// Adds the words found in [text] to the running [counts] map.
void addWordCounts(Map<String, int> counts, String text) {
  for (final match in _wordPattern.allMatches(text.toLowerCase())) {
    // match[0] has type String? (nullable). Group 0 always exists for a
    // successful match, so we assert non-null with `!`.
    final word = match[0]!;

    // counts[word] also has type int?, because the word may not be in the
    // map yet. Sound null safety will not let us write counts[word] + 1;
    // we must say what to use when it's missing (`?? 0`).
    counts[word] = (counts[word] ?? 0) + 1;
  }
}

/// Reads every file in [paths] and returns the combined word counts.
/// This is the whole job for the sequential version, and the job each
/// worker isolate runs on its share of the files in the parallel version.
Map<String, int> countFiles(List<String> paths) {
  final counts = <String, int>{};
  for (final path in paths) {
    addWordCounts(counts, readText(path));
  }
  return counts;
}

/// Adds every count in [source] into [target].
void mergeInto(Map<String, int> target, Map<String, int> source) {
  source.forEach((word, count) {
    target.update(word, (existing) => existing + count, ifAbsent: () => count);
  });
}

/// Returns the [n] most frequent words as (word, count) records, most
/// frequent first. Ties are broken alphabetically so output is deterministic.
List<(String, int)> topWords(Map<String, int> counts, int n) {
  final entries = [for (final e in counts.entries) (e.key, e.value)];
  entries.sort((a, b) {
    // Dart 3 records + destructuring patterns.
    final (wordA, countA) = a;
    final (wordB, countB) = b;
    return countA != countB ? countB.compareTo(countA) : wordA.compareTo(wordB);
  });
  return entries.take(n).toList();
}

/// True if both maps hold exactly the same words with the same counts.
/// Used to check that the parallel version gets the same answer as the
/// sequential one.
bool sameCounts(Map<String, int> a, Map<String, int> b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

/// Total number of words (not unique words) in [counts].
int totalWords(Map<String, int> counts) =>
    counts.values.fold<int>(0, (sum, count) => sum + count);
