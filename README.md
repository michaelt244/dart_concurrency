# Counting Words in Parallel with Dart Isolates

CSEN 171 term project, Team 8: Michael Tiburcio and Adian Alvarado

Counts every word in 16 text files (43 MB), first on one core and then split across 1, 2, 4 and 8 Dart isolates. It prints the times and checks that every version got the same answer.

## 1. Install the compiler

macOS:

```sh
brew tap dart-lang/dart
brew trust --formula dart-lang/dart/dart
brew install dart-lang/dart/dart
```

Check it worked: `dart --version` should print `Dart SDK version: 3.x.x`.

## 2. Install dependencies

From the project folder (the one with `pubspec.yaml`):

```sh
dart pub get
```

## 3. Compile

Not needed, `dart run` compiles and runs in one step. To build the native version used in our report:

```sh
dart compile exe bin/wordfreq.dart -o wordfreq
./wordfreq data
```

## 4. Run

```sh
dart run bin/generate_corpus.dart     # makes the 16 test files in data/
dart run bin/wordfreq.dart data       # main benchmark (about 30 s)
dart run bin/isolation_demo.dart      # shows isolates don't share memory
java java/RaceDemo.java               # Java comparison (needs Java 11+)
```

Close other heavy apps (like browsers) before the benchmark, or the times will jump around.

## Files

```
lib/word_count.dart        Word counting
lib/parallel.dart          Parallel version using isolates
bin/wordfreq.dart          Main program: benchmark and correctness check
bin/generate_corpus.dart   Makes the test files
bin/isolation_demo.dart    Demo: isolates don't share variables
java/RaceDemo.java         Demo: Java threads do, and lose updates
results/                   Our recorded output
```
