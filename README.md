# dart_concurrency

A Dart program that counts words in a bunch of text files, then does it again using multiple CPU cores at once to see how much faster it gets. We built it to get familiar with Dart isolates and concurrency.

**CSEN 171 (Programming Languages) Term Project, Team 8, Santa Clara University**

---

## Goals

1. **Learn Dart's concurrency model by using it.** Dart doesn't have shared-memory threads like Java. It has **isolates**: workers that each have their own memory and talk only by sending messages.
2. **Solve a real problem that benefits from parallelism.** Counting words across tens of megabytes of text is CPU-heavy work that splits naturally across cores.
3. **Measure the difference.** Run the same job sequentially and with 1, 2, 4, … isolates, then compare the times.
4. **Prove the parallel version is correct.** Every parallel run must produce exactly the same word counts as the sequential run, and the program checks this automatically.
5. **Show "no shared memory" directly.** A tiny demo program shows a worker isolate changing a variable while the main isolate's copy stays the same. We compare this with Java threads.

## What the program does

1. Finds every `.txt` file in a folder.
2. **Sequential version:** the main isolate reads every file, splits the text into words, and counts each word in a map (`"the" → 879,723`, …).
3. **Parallel version:** the files are split into groups of about equal size, and each group goes to its own worker isolate. Each worker counts its files and sends its map back to the main isolate, which merges them.
4. Prints a table showing how long each version took and the speedup, checks that all versions got the same answer, and lists the most common words.

## Project layout

```
dart_concurrency/
├── pubspec.yaml               Project file: requires Dart 3, no third-party packages
├── lib/
│   ├── word_count.dart        Word counting shared by both versions (so they do identical work)
│   └── parallel.dart          Isolate version: split files → Isolate.run per group → merge
└── bin/
    ├── wordfreq.dart          Main program: benchmark table, correctness check, top words
    ├── generate_corpus.dart   Creates reproducible sample text files in ./data
    └── isolation_demo.dart    ~30-line demo showing isolates don't share memory
```

---

## Step-by-step: run it yourself

### Step 0: Get the code

```sh
git clone https://github.com/michaelt244/dart_concurrency.git
cd dart_concurrency
```

(If you have the ZIP instead, unzip it and `cd` into the folder that contains `pubspec.yaml`.)

All later commands are run from this folder.

### Step 1: Install the Dart SDK (version 3.0 or newer)

Official instructions: <https://dart.dev/get-dart>

**macOS (Homebrew)**

```sh
brew tap dart-lang/dart
brew trust --formula dart-lang/dart/dart
brew install dart-lang/dart/dart
```

If Homebrew refuses with "Your Xcode is too outdated", skip Homebrew and use the official zip instead (no Xcode needed):

```sh
curl -fLO https://storage.googleapis.com/dart-archive/channels/stable/release/latest/sdk/dartsdk-macos-arm64-release.zip
unzip -q dartsdk-macos-arm64-release.zip -d ~          # creates ~/dart-sdk
export PATH="$HOME/dart-sdk/bin:$PATH"                 # add this line to ~/.zshrc to keep it
```

(On an Intel Mac, use `dartsdk-macos-x64-release.zip`.)

**Windows** (either one)

```powershell
winget install --id=Google.DartSDK -e
```

```powershell
choco install dart-sdk        # Chocolatey, from an elevated PowerShell
```

**Linux (Ubuntu/Debian)**

```sh
sudo apt-get update && sudo apt-get install apt-transport-https gpg
wget -qO- https://dl-ssl.google.com/linux/linux_signing_key.pub \
  | sudo gpg --dearmor -o /usr/share/keyrings/dart.gpg
echo 'deb [signed-by=/usr/share/keyrings/dart.gpg arch=amd64] https://storage.googleapis.com/download.dartlang.org/linux/debian stable main' \
  | sudo tee /etc/apt/sources.list.d/dart_stable.list
sudo apt-get update && sudo apt-get install dart
```

(On ARM Linux, replace `amd64` with `arm64`.)

**Alternative:** the Flutter SDK includes the full Dart SDK. If Flutter is installed, `dart` is already available.

### Step 2: Check the install

```sh
dart --version
```

You should see `Dart SDK version: 3.x.x ...`. If you see `command not found`, add the SDK's `bin` folder to your `PATH` and open a new terminal.

### Step 3: Install dependencies

The project uses only Dart's built-in libraries (`dart:io`, `dart:isolate`, `dart:convert`, `dart:math`). There are **no third-party packages**. Run this once to set up the project:

```sh
dart pub get
```

It needs no internet connection because there's nothing to download.

### Step 4: Compile (optional)

No compile step is required. `dart run` compiles the code just in time (JIT) and runs it immediately.

To build a native ahead-of-time (AOT) executable instead:

```sh
dart compile exe bin/wordfreq.dart -o wordfreq        # macOS / Linux
dart compile exe bin/wordfreq.dart -o wordfreq.exe    # Windows
```

Then use `./wordfreq data` (or `wordfreq.exe data`) in place of `dart run bin/wordfreq.dart data` in step 6.

### Step 5: Generate the sample data

```sh
dart run bin/generate_corpus.dart
```

This creates `data/book_01.txt` … `data/book_16.txt`: 16 files of 500,000 words each, about 43 MB in total. The words follow Zipf's law like real English: a few words like "the" are very common, and thousands of words are rare. The generator uses a **fixed random seed (171)**, so **every machine produces identical files**.

### Step 6: Run the benchmark

```sh
dart run bin/wordfreq.dart data
```

This does one untimed warm-up pass, then runs the sequential version, then the parallel version with 1, 2, 4, … isolates (up to your CPU core count). Each version runs 3 times and the median time is reported. Expect it to take somewhere between several seconds and a minute, depending on your machine.

### Step 7: Run the isolation demo

```sh
dart run bin/isolation_demo.dart
```

A worker isolate adds 1 to a global `counter` a thousand times. The worker reports 1000, and the main isolate's `counter` is still 0. The two isolates never shared that variable.

### Step 8 (optional): Try other settings or your own text

```sh
dart run bin/wordfreq.dart data --isolates 1,2,4,8 --runs 5 --top 20
dart run bin/generate_corpus.dart data --files 32 --words 500000   # bigger data set
dart run bin/wordfreq.dart path/to/your/books                      # any folder of .txt files
```

| Option | Meaning | Default |
|---|---|---|
| `--isolates <list>` | Comma-separated isolate counts to test | 1, 2, 4, … up to the CPU core count |
| `--runs <n>` | Times to run each version (the median time is reported) | 3 |
| `--top <n>` | Number of most common words to print | 10 |
| `--help` | Show usage | |

---

## Reading the output

The layout looks like this. The `N` values are placeholders, and your times depend on your CPU.

```
Corpus:    16 files, NN.N MB in "data"
CPU cores: 8
Runs:      each version runs 3 time(s); median time shown

Version                       Time   Speedup   Same result?
------------------------------------------------------------
sequential                 NNNN ms     1.00x   (baseline)
parallel, 1 isolate        NNNN ms     N.NNx   yes
parallel, 2 isolates       NNNN ms     N.NNx   yes
parallel, 4 isolates        NNN ms     N.NNx   yes
parallel, 8 isolates        NNN ms     N.NNx   yes

Total words:  8,000,000
Unique words: 5,000

Top 10 words:
  1. the                  879,723
  2. of                   440,213
  ...
 10. that                  87,659

Check passed: every parallel run produced exactly the same word counts as the sequential run.
```

- **Time:** the median wall-clock time for that version.
- **Speedup:** sequential time ÷ this version's time. For example, 3.50x means 3.5 times faster.
- **Same result?:** whether this run's word counts exactly match the sequential run's.
- **parallel, 1 isolate:** the same work as sequential plus the cost of starting one isolate and sending its result back. It measures the overhead of using isolates at all. On our machine that overhead was tiny (about 1.00x), because starting an isolate takes milliseconds while the counting takes seconds.

## Reproducing our results

- **These match our report exactly on any machine:** the corpus (fixed seed), total words, unique words and top-word counts.
- **These depend on your hardware:** times and speedups. Speedup should grow with the isolate count up to about your number of CPU cores, then level off. It won't be perfectly linear because some work doesn't parallelize: starting the isolates, reading files from disk, and merging the partial results in the main isolate (Amdahl's law).
- **Our numbers** (Apple M3, 4 performance + 4 efficiency cores, Dart 3.14.1) are in [`results/benchmark_apple-m3.txt`](results/benchmark_apple-m3.txt). With `dart run` (JIT), the best speedup was 3.37x at 4 isolates, and 8 isolates was slightly slower (3.06x). With the AOT executable from step 4, 8 isolates kept improving, to 4.53x.

---

## How it works

### `lib/word_count.dart`: the shared counting logic

- `countFiles(paths)` reads each file, lowercases it, finds words with a regular expression (letters, optionally joined by apostrophes, so "don't" is one word), and counts them in a `Map<String, int>`.
- The sequential version is just `countFiles(allPaths)`. Each worker isolate runs `countFiles(itsShareOfPaths)`. Both do exactly the same work, so any time difference comes from scheduling, not from different code.

### `lib/parallel.dart`: the isolate version

```dart
final groups = splitBySize(paths, isolates);       // balance work by total bytes
final partialCounts = await Future.wait([
  for (final group in groups) _countInWorker(group), // start all workers at once
]);
for (final partial in partialCounts) mergeInto(total, partial);

Future<Map<String, int>> _countInWorker(List<String> group) =>
    Isolate.run(() => countFiles(group));          // runs in a brand-new isolate
```

- `Isolate.run` starts a new isolate with **its own heap**, runs the function there, sends the return value back as a **message**, and shuts the isolate down.
- Each worker receives only a list of **file paths** and reads the files itself, so the large file contents are never passed between isolates.
- `splitBySize` hands out files from largest to smallest, always to the worker with the least work so far, so no worker ends up with much more than the others.
- `Future.wait` doesn't block the main isolate. It completes when every worker has replied.

### Why no locks are needed

The workers can't touch the main isolate's map or each other's maps. The only way data moves is through messages. Data races on the counts are therefore impossible by design, and there's no `synchronized` and no `ConcurrentHashMap`. In Java, all threads share one heap, so preventing races depends on the programmer using locks or thread-safe collections correctly.

## Programming-language concepts in the code

| Concept | Where | What it shows |
|---|---|---|
| Isolates / message passing | `lib/parallel.dart` (`_countInWorker`), `bin/isolation_demo.dart` | Concurrency without shared memory: each isolate has its own heap and globals |
| Async / Futures | `countFilesInParallel`, `main` in `bin/wordfreq.dart` | `async`/`await` and `Future.wait` coordinate the workers without blocking |
| Sound null safety | `addWordCounts` in `lib/word_count.dart` | `counts[word]` is `int?`. The compiler forces `?? 0` before adding 1 |
| Records & patterns (Dart 3) | `topWords`, `timeIt`, `Options` | Functions return `(word, count)` tuples, which are destructured with `final (word, count) = ...` |
| Exhaustive switch expression | `printRow` in `bin/wordfreq.dart` | The compiler checks that `bool?` cases `null`, `true` and `false` are all handled |
| Static typing + inference | throughout | `final counts = <String, int>{}` is fully typed without spelling out every type |

## Troubleshooting

| Problem | Fix |
|---|---|
| `dart: command not found` | Add the Dart SDK's `bin` folder to `PATH`, then open a new terminal |
| `The current Dart SDK version is 2.x` | Upgrade to Dart 3 (step 1) |
| `Folder not found: "data"` | Run step 5 (`dart run bin/generate_corpus.dart`) first |
| Speedup is about 1x or worse | Your machine may have few cores, or the data set is too small. Try `--files 32` in step 5 |
