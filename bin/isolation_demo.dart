/// A tiny demo of the key idea behind isolates: they do NOT share memory.
///
/// Run it with:  dart run bin/isolation_demo.dart
///
/// In Java, two threads that touch the same field are touching the same
/// memory, so a change made by one thread is visible to the other (and,
/// without locks, updates can be lost to race conditions). A Dart isolate
/// gets its own copy of every global variable, so a worker can't change
/// the main isolate's data. The only way results get back is as a message.
import 'dart:isolate';

/// A global (top-level) variable. Every isolate has its OWN copy of it.
int counter = 0;

Future<void> main() async {
  print('Main isolate, before:   counter = $counter');

  // Isolate.run starts a new isolate, runs the function there, and sends
  // the function's return value back to us as a message.
  final workerResult = await Isolate.run(addOneThousand);

  print('Worker isolate:         counter = $workerResult '
      '(after adding 1 a thousand times)');
  print('Main isolate, after:    counter = $counter');
  print('');
  print("The worker changed its own copy of `counter`. The main isolate's "
      'copy never changed.');
  print('Data only came back as the message returned by Isolate.run.');
}

/// Runs inside the worker isolate.
int addOneThousand() {
  for (var i = 0; i < 1000; i++) {
    counter++; // Changes the worker's own copy only.
  }
  return counter;
}
