/// The parallel version: split the files into groups and count each group
/// in its own isolate, then merge the partial results.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'word_count.dart';

/// Counts words across [paths] using up to [isolates] worker isolates.
Future<Map<String, int>> countFilesInParallel(
  List<String> paths,
  int isolates,
) async {
  final groups = splitBySize(paths, isolates);

  // Start every worker at once, then wait for all of them to finish.
  // Future.wait doesn't block the main isolate; it just completes when
  // every worker has sent its result back.
  final partialCounts = await Future.wait([
    for (final group in groups) _countInWorker(group),
  ]);

  // Back in the main isolate: combine the workers' partial results.
  final total = <String, int>{};
  for (final partial in partialCounts) {
    mergeInto(total, partial);
  }
  return total;
}

/// Runs [countFiles] on [group] inside a brand-new isolate.
///
/// Isolate.run:
///   1. spawns a new isolate with its own memory heap (and its own copy of
///      every global variable), so it cannot see or modify ours,
///   2. runs the function there,
///   3. sends the return value back to the main isolate as a message, and
///   4. shuts the worker down.
///
/// The only thing the worker receives is `group`, a list of file paths.
/// The worker reads the files itself, so the large file contents never have
/// to be copied between isolates. Only the small word-count map comes back.
///
/// (This is a separate, non-async function on purpose: the closure passed to
/// Isolate.run should capture only `group` and nothing else.)
Future<Map<String, int>> _countInWorker(List<String> group) =>
    Isolate.run(() => countFiles(group));

/// Splits [paths] into at most [groups] lists with roughly equal total size
/// in bytes, so no isolate is stuck with much more work than the others.
///
/// Greedy strategy: take files from largest to smallest and always give the
/// next file to the group that currently has the least work.
List<List<String>> splitBySize(List<String> paths, int groups) {
  final groupCount = min(groups, paths.length);
  final sizes = {for (final path in paths) path: File(path).lengthSync()};
  final largestFirst = [...paths]
    ..sort((a, b) => sizes[b]!.compareTo(sizes[a]!));

  final buckets = List.generate(groupCount, (_) => <String>[]);
  final loads = List.filled(groupCount, 0);
  for (final path in largestFirst) {
    var lightest = 0;
    for (var i = 1; i < groupCount; i++) {
      if (loads[i] < loads[lightest]) lightest = i;
    }
    buckets[lightest].add(path);
    loads[lightest] += sizes[path]!;
  }
  return buckets;
}
