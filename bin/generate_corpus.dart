/// Makes the test files for the benchmark: 16 files of 500,000 words each
/// (about 43 MB). It always starts from the same random seed, so every
/// computer gets exactly the same files and the same word counts.
///
///   dart run bin/generate_corpus.dart [folder] [--files N] [--words N] [--seed N]
import 'dart:io';
import 'dart:math';

/// Real English words, most common first, so the top-10 list looks familiar.
final commonWords = '''
the of and to a in is it you that he was for on are with as i his they be
at one have this from or had by not but what some we can out other were
all there when up use your how said an each she which do their time if
will way about many then them would like so these her long make thing see
him two has look more day could go come did number sound no most people
my over know water than call first who may down side been now find don't
it's can't isolate dart language program
'''
    .trim()
    .split(RegExp(r'\s+'));

/// Syllables for making up rarer words, so there are 5,000 different words.
final syllables = '''
ka lo mi ren ta vor el sun dri pa qua nor be fi zan tor li ma ost ver shi
gal tem ru den cro ix pol har nu
'''
    .trim()
    .split(RegExp(r'\s+'));

const vocabularySize = 5000;

void main(List<String> args) {
  var folder = 'data';
  var fileCount = 16;
  var wordsPerFile = 500000;
  var seed = 171;

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--files':
        fileCount = int.parse(args[++i]);
      case '--words':
        wordsPerFile = int.parse(args[++i]);
      case '--seed':
        seed = int.parse(args[++i]);
      default:
        folder = args[i];
    }
  }

  final random = Random(seed);
  final vocabulary = buildVocabulary(random);
  final sampler = ZipfSampler(vocabulary.length);

  final dir = Directory(folder)..createSync(recursive: true);
  var totalBytes = 0;
  for (var f = 1; f <= fileCount; f++) {
    final text = generateText(random, vocabulary, sampler, wordsPerFile);
    final name = 'book_${f.toString().padLeft(2, '0')}.txt';
    final file = File('${dir.path}${Platform.pathSeparator}$name')
      ..writeAsStringSync(text);
    totalBytes += file.lengthSync();
  }

  final mb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
  print('Wrote $fileCount files ($mb MB, $wordsPerFile words each) '
      'to "${dir.path}" using seed $seed.');
}

List<String> buildVocabulary(Random random) {
  final words = <String>{...commonWords};
  while (words.length < vocabularySize) {
    final syllableCount = 2 + random.nextInt(2);
    final word = [
      for (var s = 0; s < syllableCount; s++)
        syllables[random.nextInt(syllables.length)],
    ].join();
    words.add(word);
  }
  return words.toList();
}

/// Writes sentences of 6-20 words with capitals and periods, so the counter
/// has to deal with punctuation and case like it would in real text.
String generateText(
  Random random,
  List<String> vocabulary,
  ZipfSampler sampler,
  int wordCount,
) {
  final buffer = StringBuffer();
  var written = 0;
  while (written < wordCount) {
    final sentenceLength = min(6 + random.nextInt(15), wordCount - written);
    for (var w = 0; w < sentenceLength; w++) {
      var word = vocabulary[sampler.next(random)];
      if (w == 0) word = word[0].toUpperCase() + word.substring(1);
      buffer.write(word);
      buffer.write(w == sentenceLength - 1 ? '.' : ' ');
    }
    written += sentenceLength;
    buffer.write(random.nextInt(6) == 0 ? '\n\n' : ' ');
  }
  return buffer.toString();
}

/// Picks words the way real text uses them (Zipf's law): the 2nd most common
/// word shows up about half as often as the 1st, the 3rd about a third, etc.
class ZipfSampler {
  ZipfSampler(int size) : _cumulative = List<double>.filled(size, 0.0) {
    var total = 0.0;
    for (var rank = 1; rank <= size; rank++) {
      total += 1 / rank;
      _cumulative[rank - 1] = total;
    }
  }

  final List<double> _cumulative;

  int next(Random random) {
    final target = random.nextDouble() * _cumulative.last;
    var low = 0;
    var high = _cumulative.length - 1;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (_cumulative[mid] < target) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }
}
