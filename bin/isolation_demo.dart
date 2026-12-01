/// Shows that isolates don't share memory.
///
/// A worker isolate adds 1 to the global `counter` a thousand times. The main
/// isolate's `counter` stays 0, because each isolate has its own copy.
/// Compare with java/RaceDemo.java, where threads share one counter.
import 'dart:isolate';

int counter = 0;

Future<void> main() async {
  print('Main isolate before:  counter = $counter');

  final workerResult = await Isolate.run(addOneThousand);

  print('Worker isolate:       counter = $workerResult');
  print('Main isolate after:   counter = $counter');
  print('');
  print('The worker only changed its own copy of counter.');
}

int addOneThousand() {
  for (var i = 0; i < 1000; i++) {
    counter++;
  }
  return counter;
}
