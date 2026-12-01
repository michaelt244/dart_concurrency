/// The parallel version: split the files into groups, count each group in
/// its own isolate, then add the results together.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'word_count.dart';

/// Returns the word counts and how long the slowest isolate spent counting.
Future<(Map<String, int>, Duration)> countFilesInParallel(
  List<String> paths,
  int isolates,
) async {
  final groups = splitBySize(paths, isolates);

  // Start every isolate at once and wait until they've all sent results back.
  final results = await Future.wait([
    for (final group in groups) countInIsolate(group),
  ]);

  final total = <String, int>{};
  var slowest = Duration.zero;
  for (final (counts, time) in results) {
    mergeInto(total, counts);
    if (time > slowest) slowest = time;
  }
  return (total, slowest);
}

/// Counts [group] in a new isolate. The isolate has its own memory, so it
/// can't touch anything in the main isolate. It only gets file names, reads
/// the files itself, and sends back its counts and how long it took.
///
/// This is its own small function so the closure only captures `group`.
Future<(Map<String, int>, Duration)> countInIsolate(List<String> group) =>
    Isolate.run(() => timedCount(group));

(Map<String, int>, Duration) timedCount(List<String> group) {
  final clock = Stopwatch()..start();
  final counts = countFiles(group);
  return (counts, clock.elapsed);
}

/// Splits the files into groups of about the same total size: biggest file
/// first, always to the group with the least work so far.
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
