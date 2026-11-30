/// Word-frequency benchmark: sequential vs. Dart isolates.
///
/// Counts how often every word appears across a folder of .txt files, once
/// sequentially (one isolate does everything) and then in parallel (the files
/// are split across several worker isolates). It prints a timing table, checks
/// that every parallel run got exactly the same answer as the sequential run,
/// and lists the most common words.
import 'dart:io';
import 'dart:math';

import 'package:isolate_wordfreq/parallel.dart';
import 'package:isolate_wordfreq/word_count.dart';

const usage = '''
Usage: dart run bin/wordfreq.dart <folder> [options]

Counts word frequencies across every .txt file in <folder> (including
subfolders), first sequentially and then in parallel with Dart isolates,
and compares the run times.

Options:
  --isolates <list>  Comma-separated isolate counts to test, e.g. 1,2,4,8
                     (default: 1, 2, 4, ... up to this machine's CPU cores)
  --runs <n>         How many times to run each version; the median time
                     is reported (default: 3)
  --top <n>          How many of the most common words to print (default: 10)
  -h, --help         Show this message
''';

/// Parsed command-line options. A Dart 3 record with named fields.
typedef Options = ({String folder, List<int> isolates, int runs, int top});

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    print(usage);
    return;
  }

  final options = tryParseArgs(args);
  if (options == null) {
    exitCode = 64; // Standard exit code for "bad command-line usage".
    return;
  }

  if (!Directory(options.folder).existsSync()) {
    stderr.writeln('Folder not found: "${options.folder}"');
    stderr.writeln('Tip: run `dart run bin/generate_corpus.dart` to create '
        'sample data in ./data');
    exitCode = 66;
    return;
  }

  final paths = findTextFiles(options.folder);
  if (paths.isEmpty) {
    stderr.writeln('No .txt files found in "${options.folder}".');
    exitCode = 66;
    return;
  }

  final totalBytes =
      paths.fold<int>(0, (sum, path) => sum + File(path).lengthSync());
  print('Corpus:    ${paths.length} files, ${formatMegabytes(totalBytes)} '
      'in "${options.folder}"');
  print('CPU cores: ${Platform.numberOfProcessors}');
  print('Runs:      each version runs ${options.runs} time(s); '
      'median time shown');
  print('');

  // --- Warm-up: one untimed pass. It loads the files into the OS file cache
  // and lets the JIT compile the counting code, so the first timed version
  // (sequential) isn't unfairly slowed down by cold-start costs.
  countFiles(paths);

  // --- Sequential baseline: one isolate (the main one) does all the work.
  final (seqTime, seqCounts) =
      await timeIt(options.runs, () async => countFiles(paths));

  print('${'Version'.padRight(24)}${'Time'.padLeft(10)}'
      '${'Speedup'.padLeft(10)}   Same result?');
  print('-' * 60);
  printRow('sequential', seqTime, seqTime, null);

  // --- Parallel: split the files across n worker isolates.
  var allMatch = true;
  for (final n in options.isolates) {
    final (time, counts) = await timeIt(
      options.runs,
      () => countFilesInParallel(paths, n),
    );
    final matches = sameCounts(seqCounts, counts);
    allMatch = allMatch && matches;
    printRow(
        "parallel, $n isolate${n == 1 ? '' : 's'}", time, seqTime, matches);
  }

  print('');
  print('Total words:  ${withCommas(totalWords(seqCounts))}');
  print('Unique words: ${withCommas(seqCounts.length)}');
  print('');
  print('Top ${options.top} words:');
  final top = topWords(seqCounts, options.top);
  for (var i = 0; i < top.length; i++) {
    final (word, count) = top[i]; // Destructure the (word, count) record.
    final rank = '${i + 1}.'.padLeft(4);
    print('$rank ${word.padRight(16)}${withCommas(count).padLeft(12)}');
  }

  print('');
  if (allMatch) {
    print('Check passed: every parallel run produced exactly the same word '
        'counts as the sequential run.');
  } else {
    print('Check FAILED: a parallel run produced different word counts.');
    exitCode = 1;
  }
}

/// Runs [job] [runs] times. Returns the median time and the job's result.
Future<(Duration, Map<String, int>)> timeIt(
  int runs,
  Future<Map<String, int>> Function() job,
) async {
  final times = <Duration>[];
  var result = <String, int>{};
  for (var i = 0; i < runs; i++) {
    final watch = Stopwatch()..start();
    result = await job();
    watch.stop();
    times.add(watch.elapsed);
  }
  times.sort();
  return (times[times.length ~/ 2], result);
}

void printRow(String label, Duration time, Duration baseline, bool? matches) {
  final speedup = baseline.inMicroseconds / max(1, time.inMicroseconds);
  final speedupText = '${speedup.toStringAsFixed(2)}x';
  // A switch expression; the compiler checks that every case of bool? is
  // handled (null, true, false).
  final check = switch (matches) {
    null => '(baseline)',
    true => 'yes',
    false => 'NO',
  };
  print('${label.padRight(24)}${formatMillis(time).padLeft(10)}'
      '${speedupText.padLeft(10)}   $check');
}

/// Every .txt file under [folder], sorted so the order is the same on
/// every machine.
List<String> findTextFiles(String folder) => [
      for (final entity in Directory(folder).listSync(recursive: true))
        if (entity is File && entity.path.toLowerCase().endsWith('.txt'))
          entity.path,
    ]..sort();

/// Parses the command line, or prints an error and returns null.
Options? tryParseArgs(List<String> args) {
  try {
    return parseArgs(args);
  } on FormatException catch (e) {
    stderr.writeln('Error: ${e.message}');
    stderr.writeln('');
    stderr.writeln(usage);
    return null;
  }
}

Options parseArgs(List<String> args) {
  String? folder;
  List<int>? isolates;
  var runs = 3;
  var top = 10;

  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    switch (arg) {
      case '--isolates':
        isolates = valueAfter(args, ++i, arg)
            .split(',')
            .map(parsePositiveInt)
            .toList();
      case '--runs':
        runs = parsePositiveInt(valueAfter(args, ++i, arg));
      case '--top':
        top = parsePositiveInt(valueAfter(args, ++i, arg));
      case _ when arg.startsWith('-'):
        throw FormatException('Unknown option: $arg');
      default:
        if (folder != null) {
          throw FormatException('Only one folder can be given.');
        }
        folder = arg;
    }
  }

  if (folder == null) {
    throw FormatException('Missing the <folder> argument.');
  }
  return (
    folder: folder,
    isolates: isolates ?? defaultIsolateCounts(),
    runs: runs,
    top: top,
  );
}

String valueAfter(List<String> args, int index, String option) {
  if (index >= args.length) {
    throw FormatException('$option needs a value.');
  }
  return args[index];
}

int parsePositiveInt(String text) {
  final value = int.tryParse(text.trim());
  if (value == null || value < 1) {
    throw FormatException('Expected a positive whole number, got "$text".');
  }
  return value;
}

/// 1, 2, 4, 8, ... up to (and including) the number of CPU cores.
List<int> defaultIsolateCounts() {
  final cores = Platform.numberOfProcessors;
  final counts = <int>[];
  for (var n = 1; n < cores; n *= 2) {
    counts.add(n);
  }
  counts.add(cores);
  return counts;
}

String formatMillis(Duration d) => '${withCommas(d.inMilliseconds)} ms';

String formatMegabytes(int bytes) =>
    '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

/// 1234567 -> "1,234,567"
String withCommas(int n) {
  final digits = n.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
