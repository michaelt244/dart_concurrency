/// The main program. Counts words on one core, then with 1, 2, 4, ...
/// isolates, prints how long each took, and checks that they all got the
/// same answer.
///
///   dart run bin/wordfreq.dart [folder] [--isolates 1,2,4,8] [--runs N] [--top N]
import 'dart:io';
import 'dart:math';

import 'package:isolate_wordfreq/parallel.dart';
import 'package:isolate_wordfreq/word_count.dart';

Future<void> main(List<String> args) async {
  var folder = 'data';
  var isolateCounts = defaultIsolateCounts();
  var runs = 3;
  var top = 10;

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--isolates':
        isolateCounts = args[++i].split(',').map(int.parse).toList();
      case '--runs':
        runs = int.parse(args[++i]);
      case '--top':
        top = int.parse(args[++i]);
      default:
        folder = args[i];
    }
  }

  if (!Directory(folder).existsSync()) {
    print('Folder "$folder" not found. '
        'Run "dart run bin/generate_corpus.dart" first.');
    exitCode = 1;
    return;
  }

  final paths = [
    for (final file in Directory(folder).listSync(recursive: true))
      if (file is File && file.path.endsWith('.txt')) file.path,
  ]..sort();
  final megabytes =
      paths.fold<int>(0, (sum, path) => sum + File(path).lengthSync()) /
          (1024 * 1024);

  print('${paths.length} files, ${megabytes.toStringAsFixed(1)} MB, '
      '${Platform.numberOfProcessors} CPU cores');
  print('Each version runs $runs times. The middle time is shown.');
  print('');

  // One untimed practice pass, so the first timed run doesn't also pay for
  // loading the files from disk and warming up Dart.
  countFiles(paths);

  final (oneCoreTime, oneCoreCounts) =
      await timeIt(runs, () async => countFiles(paths));

  print('Version           Time   Speedup   Same answer?');
  print('-' * 50);
  printRow('1 core', oneCoreTime, oneCoreTime, null);

  var allMatch = true;
  final breakdown = <(int, Duration, Duration)>[];
  for (final n in isolateCounts) {
    final (time, (counts, counting)) =
        await timeIt(runs, () => countFilesInParallel(paths, n));
    final matches = sameCounts(oneCoreCounts, counts);
    allMatch = allMatch && matches;
    breakdown.add((n, time, counting));
    printRow('$n isolate${n == 1 ? '' : 's'}', time, oneCoreTime, matches);
  }

  print('');
  print('Where the time goes');
  print('Isolates      Ideal   Counting   Overhead');
  print('-' * 42);
  for (final (n, time, counting) in breakdown) {
    print('${'$n'.padRight(8)}'
        '${ms(oneCoreTime ~/ n).padLeft(11)}'
        '${ms(counting).padLeft(11)}'
        '${ms(time - counting).padLeft(11)}');
  }
  print('Ideal is a perfect speedup. Counting is the slowest isolate.');
  print('Overhead is starting the isolates and combining their results.');

  print('');
  print('${withCommas(totalWords(oneCoreCounts))} words, '
      '${withCommas(oneCoreCounts.length)} different words. Most common:');
  final topList = topWords(oneCoreCounts, top);
  for (var i = 0; i < topList.length; i++) {
    final (word, count) = topList[i];
    print('${'${i + 1}.'.padLeft(4)} ${word.padRight(10)}'
        '${withCommas(count).padLeft(10)}');
  }

  print('');
  if (allMatch) {
    print('Check passed: every version got the same word counts.');
  } else {
    print('Check FAILED: some versions got different word counts.');
    exitCode = 1;
  }
}

/// Runs [job] several times and returns the middle time and its result.
Future<(Duration, T)> timeIt<T>(int runs, Future<T> Function() job) async {
  final results = <(Duration, T)>[];
  for (var i = 0; i < runs; i++) {
    final clock = Stopwatch()..start();
    final result = await job();
    results.add((clock.elapsed, result));
  }
  results.sort((a, b) => a.$1.compareTo(b.$1));
  return results[results.length ~/ 2];
}

void printRow(String label, Duration time, Duration oneCore, bool? matches) {
  final speedup = oneCore.inMicroseconds / max(1, time.inMicroseconds);
  final answer = switch (matches) {
    null => '-',
    true => 'yes',
    false => 'NO',
  };
  print('${label.padRight(12)}${ms(time).padLeft(10)}'
      '${'${speedup.toStringAsFixed(2)}x'.padLeft(10)}   $answer');
}

/// 1, 2, 4, 8, ... up to the number of CPU cores.
List<int> defaultIsolateCounts() {
  final cores = Platform.numberOfProcessors;
  return [for (var n = 1; n < cores; n *= 2) n, cores];
}

String ms(Duration d) => '${withCommas(d.inMilliseconds)} ms';

String withCommas(int n) {
  final digits = n.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
