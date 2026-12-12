import 'package:flutter_test/flutter_test.dart';
import 'package:passago_app/logic/queue_logic.dart';
import 'package:passago_app/models.dart';

/// A queue entry with a real quota, so completion = passengers / quota.
QueueEntry d(
  String id,
  int passengers,
  int quota, {
  int skips = 0,
  bool eligible = true,
}) =>
    QueueEntry(
      id: id,
      name: 'Driver $id',
      bodyNo: id,
      passengers: passengers,
      quota: quota,
      skips: skips,
      eligible: eligible,
    );

/// An entry that only knows its completion fraction (no quota).
QueueEntry f(String id, int passengers, double completion, {int skips = 0}) =>
    QueueEntry(
      id: id,
      name: 'Driver $id',
      bodyNo: id,
      passengers: passengers,
      quotaCompletion: completion,
      skips: skips,
    );

void main() {
  group('pickNext', () {
    test('empty line has nobody next', () {
      expect(pickNext([]), isNull);
    });

    test('multiple joins: only the first three are considered', () {
      final line = [d('a', 5, 20), d('b', 2, 20), d('c', 4, 20), d('e', 0, 20)];
      // e has the lowest completion but is 4th in line.
      expect(pickNext(line)!.id, 'b');
    });

    test('spec example: D2 (33.3%) beats D1 (40%) and D3 (40%)', () {
      final line = [d('D1', 8, 20), d('D2', 5, 15), d('D3', 6, 15)];
      expect(pickNext(line)!.id, 'D2');
    });

    test('different quotas: a bigger count can still be lower completion', () {
      final line = [d('a', 10, 20), d('b', 6, 10), d('c', 7, 20)];
      expect(pickNext(line)!.id, 'c'); // 35% < 50% < 60%
    });

    test('completion compares exactly, with no rounding error', () {
      // 1/3 and 2/6 are equal; floating point could disagree.
      final line = [d('a', 2, 6), d('b', 1, 3)];
      expect(compareCompletion(line[0], line[1]), 0);
      // Equal completion, so fewer passengers wins.
      expect(pickNext(line)!.id, 'b');
    });

    test('equal completion: fewer passengers wins', () {
      final line = [d('a', 8, 20), d('b', 4, 10), d('c', 2, 5)];
      expect(pickNext(line)!.id, 'c');
    });

    test('equal completion and passengers: earlier in line wins', () {
      final line = [d('a', 4, 10), d('b', 4, 10), d('c', 4, 10)];
      expect(pickNext(line)!.id, 'a');
      expect(pickNext([line[1], line[2]])!.id, 'b');
    });

    test('works from completion alone when no quota is known', () {
      final line = [f('a', 8, 0.8), f('b', 2, 0.2), f('c', 5, 0.5)];
      expect(pickNext(line)!.id, 'b');
    });

    test('the same line always gives the same answer', () {
      final line = [d('a', 3, 10), d('b', 3, 10), d('c', 1, 10)];
      final answers = {for (var i = 0; i < 10; i++) pickNext(line)!.id};
      expect(answers, {'c'});
    });
  });

  group('max skips', () {
    test('a driver skipped twice goes next, even with higher completion', () {
      final line = [d('a', 9, 10, skips: 2), d('b', 0, 10), d('c', 1, 10)];
      expect(pickNext(line)!.id, 'a');
    });

    test('a driver skipped once is not yet forced', () {
      final line = [d('a', 9, 10, skips: 1), d('b', 0, 10), d('c', 1, 10)];
      expect(pickNext(line)!.id, 'b');
    });

    test('nobody is ever skipped more than twice', () {
      // A strong driver sits first while fresh low-completion drivers keep
      // arriving behind. Skips must never pass the limit.
      final line = [d('a', 9, 20), d('b', 0, 20), d('c', 0, 20), d('x', 0, 20)];
      var extra = 0;
      var rounds = 0;
      while (line.isNotEmpty && rounds < 30) {
        for (final x in line) {
          expect(x.skips <= maxSkips, isTrue, reason: '${x.id} over limit');
        }
        final next = pickNext(line);
        if (next == null) break;
        dispatch(line, next.id);
        line.add(d('n${extra++}', 0, 20)); // a new driver joins at the end
        rounds++;
      }
      expect(rounds, 30);
    });

    test('two forced drivers: skip count is capped, both still served', () {
      final line = [d('a', 9, 10, skips: 2), d('b', 9, 10, skips: 2)];
      expect(pickNext(line)!.id, 'a');
      dispatch(line, 'a');
      expect(line.single.skips, 2);
      expect(pickNext(line)!.id, 'b');
    });

    test('leaving out of order counts one skip per window driver ahead', () {
      final line = [d('a', 5, 20), d('b', 4, 20), d('c', 1, 20)];
      expect(dispatch(line, 'c'), isTrue);
      expect(line.map((x) => x.id), ['a', 'b']);
      expect(line[0].skips, 1);
      expect(line[1].skips, 1);
    });

    test('drivers outside the window or at quota are not counted as skipped',
        () {
      final line = [
        d('q', 10, 10), // at quota: not in window
        d('a', 5, 20),
        d('b', 5, 20),
        d('c', 5, 20),
        d('far', 0, 20), // 5th: outside the window
      ];
      expect(skippedWhenLeaving(line, 'far'), ['a', 'b', 'c']);
      expect(skippedWhenLeaving(line, 'c'), ['a', 'b']);
    });

    test('the first driver leaving skips nobody', () {
      final line = [d('a', 5, 20), d('b', 4, 20)];
      dispatch(line, 'a');
      expect(line.single.skips, 0);
    });
  });

  group('quota and eligibility', () {
    test('a driver at quota gets no priority, even with the lowest numbers',
        () {
      final line = [d('a', 10, 10), d('b', 5, 10), d('c', 7, 10)];
      expect(atQuota(line[0]), isTrue);
      expect(pickNext(line)!.id, 'b');
    });

    test('at-quota drivers do not take a window slot', () {
      final line = [
        d('q1', 10, 10),
        d('q2', 12, 10),
        d('a', 9, 10),
        d('b', 8, 10),
        d('c', 7, 10),
        d('e', 0, 10),
      ];
      expect(dispatchWindow(line).map((x) => x.id), ['a', 'b', 'c']);
      expect(pickNext(line)!.id, 'c');
    });

    test('nobody next when everyone is at quota', () {
      expect(pickNext([d('a', 10, 10), d('b', 11, 10)]), isNull);
    });

    test('a driver at quota is not forced by skips', () {
      final line = [d('a', 10, 10, skips: 2), d('b', 1, 10)];
      expect(pickNext(line)!.id, 'b');
    });

    test('ineligible drivers are passed over', () {
      final line = [d('a', 0, 10, eligible: false), d('b', 5, 10)];
      expect(pickNext(line)!.id, 'b');
    });

    test('raising the quota puts a driver back in contention', () {
      final a = d('a', 10, 10);
      expect(pickNext([a, d('b', 5, 10)])!.id, 'b');
      final raised = d('a', 10, 20); // 50%
      expect(pickNext([raised, d('b', 9, 10)])!.id, 'a');
    });
  });

  group('breaks and rejoin', () {
    test('a driver who takes a break and rejoins goes to the end', () {
      final line = [d('a', 1, 10), d('b', 2, 10), d('c', 3, 10)];
      line.removeWhere((x) => x.id == 'a'); // break: leave the queue
      line.add(d('a', 1, 10)); // rejoin at the end, skips reset
      expect(line.map((x) => x.id), ['b', 'c', 'a']);
      expect(positionOf(line, 'a'), 3);
      expect(line.last.skips, 0);
    });

    test('a driver on break is never picked', () {
      final line = [d('b', 2, 10), d('c', 3, 10)];
      expect(pickNext(line)!.id, 'b');
      expect(line.any((x) => x.id == 'a'), isFalse);
    });
  });

  group('simulation', () {
    test('everyone present is eventually served, in a repeatable order', () {
      List<String> run() {
        final line = [
          d('a', 8, 20),
          d('b', 5, 15),
          d('c', 6, 15),
          d('e', 2, 10),
          d('g', 9, 10),
        ];
        final order = <String>[];
        while (pickNext(line) != null) {
          final next = pickNext(line)!;
          order.add(next.id);
          dispatch(line, next.id);
        }
        return order;
      }

      final first = run();
      expect(first, run());
      expect(first.toSet(), {'a', 'b', 'c', 'e', 'g'});
    });
  });

  test('position is 1-based and null when not in line', () {
    final line = [d('a', 1, 10), d('b', 1, 10)];
    expect(positionOf(line, 'b'), 2);
    expect(positionOf(line, 'z'), isNull);
  });
}
