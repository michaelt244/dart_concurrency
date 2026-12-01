/**
 * The Java side of our comparison. Two threads add 1 to the same counter a
 * million times each, so the answer should be 2,000,000. Without a lock,
 * updates get lost: counter++ is really "read, add, write", and when both
 * threads read the same old value, one of the adds disappears.
 *
 * Run with Java 11 or newer:  java java/RaceDemo.java
 * Compare with bin/isolation_demo.dart, where isolates can't share a counter.
 */
public class RaceDemo {
    static final int ADDS_PER_THREAD = 1_000_000;

    // One copy, shared by every thread.
    static int counter = 0;

    static final Object lock = new Object();

    public static void main(String[] args) throws InterruptedException {
        System.out.printf("Two threads each add 1 to the same counter %,d times.%n",
                ADDS_PER_THREAD);
        System.out.printf("The total should be %,d.%n", 2 * ADDS_PER_THREAD);
        System.out.println();

        for (int run = 1; run <= 3; run++) {
            counter = 0;
            runTwoThreads(() -> counter++);
            report("No lock, try " + run, counter);
        }
        System.out.println();

        // Java's fix: the programmer has to remember to add a lock.
        counter = 0;
        runTwoThreads(() -> {
            synchronized (lock) {
                counter++;
            }
        });
        report("With lock    ", counter);

    }

    static void runTwoThreads(Runnable step) throws InterruptedException {
        Runnable work = () -> {
            for (int i = 0; i < ADDS_PER_THREAD; i++) {
                step.run();
            }
        };
        Thread a = new Thread(work);
        Thread b = new Thread(work);
        a.start();
        b.start();
        a.join();
        b.join();
    }

    static void report(String label, int total) {
        int lost = 2 * ADDS_PER_THREAD - total;
        System.out.printf("%s  counter = %,9d   %s%n", label, total,
                lost == 0 ? "correct" : String.format("%,d lost", lost));
    }
}
