import 'package:flutter_test/flutter_test.dart';
import 'package:passago_app/logic/queue_logic.dart';
import 'package:passago_app/models.dart';

QueueEntry e(String id, int passengers) => QueueEntry(
      id: id,
      name: 'Driver $id',
      bodyNo: id,
      passengers: passengers,
    );

void main() {
  test('empty line has nobody next', () {
    expect(pickNext([]), isNull);
    expect(rankLine([]), isEmpty);
  });

  test('the whole line is ordered by fewest passengers', () {
    final line = [e('a', 5), e('b', 2), e('c', 4), e('d', 0)];
    expect(rankLine(line).map((x) => x.id), ['d', 'b', 'c', 'a']);
    expect(pickNext(line)!.id, 'd');
  });

  test('a tie keeps arrival order', () {
    final line = [e('a', 3), e('b', 1), e('c', 3), e('d', 1)];
    expect(rankLine(line).map((x) => x.id), ['b', 'd', 'a', 'c']);
  });

  test('ranking does not change the arrival-order list', () {
    final line = [e('a', 5), e('b', 2)];
    rankLine(line);
    expect(line.map((x) => x.id), ['a', 'b']);
  });

  test('dispatch removes the driver and reports a missing one', () {
    final line = [e('a', 5), e('b', 4)];
    expect(dispatch(line, 'a'), isTrue);
    expect(line.map((x) => x.id), ['b']);
    expect(dispatch(line, 'z'), isFalse);
  });

  test('position is 1-based in the ranked line and null when not in line', () {
    final line = [e('a', 4), e('b', 1)];
    expect(positionOf(line, 'b'), 1);
    expect(positionOf(line, 'a'), 2);
    expect(positionOf(line, 'z'), isNull);
  });

  test('a driver who serves a passenger and rejoins moves back', () {
    final line = [e('a', 1), e('b', 2)];
    expect(pickNext(line)!.id, 'a');
    line.first.passengers = 3; // a is no longer fewest
    expect(pickNext(line)!.id, 'b');
  });
}
