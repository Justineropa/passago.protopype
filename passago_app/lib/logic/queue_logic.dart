import '../models.dart';

/// The queue rules, kept free of any screen code so they are easy to test.
///
/// The line is ORDERED by passengers served this shift: the driver with the
/// fewest passengers is first. Drivers with the same count keep the order they
/// arrived in. The first driver in the ranked line is "Next".
///
/// This only shows the order. The app cannot force who gets a passenger, and
/// a passenger who hails a tricycle on the road is not affected by it.

/// The line ranked by fewest passengers. [line] must be in ARRIVAL order;
/// the sort is stable, so ties keep arrival order. Returns a new list.
List<QueueEntry> rankLine(List<QueueEntry> line) {
  final indexed = [
    for (var i = 0; i < line.length; i++) (i, line[i]),
  ];
  indexed.sort((a, b) {
    final byPassengers = a.$2.passengers.compareTo(b.$2.passengers);
    return byPassengers != 0 ? byPassengers : a.$1.compareTo(b.$1);
  });
  return [for (final item in indexed) item.$2];
}

/// Who is next: first in the ranked line, or null if the line is empty.
QueueEntry? pickNext(List<QueueEntry> line) {
  final ranked = rankLine(line);
  return ranked.isEmpty ? null : ranked.first;
}

/// Removes [id] from the line because that driver left it (loaded a
/// passenger). Returns false if [id] is not in the line.
bool dispatch(List<QueueEntry> line, String id) {
  final index = line.indexWhere((e) => e.id == id);
  if (index == -1) return false;
  line.removeAt(index);
  return true;
}

/// 1-based position in the RANKED line, or null if not in it.
int? positionOf(List<QueueEntry> line, String id) {
  final ranked = rankLine(line);
  final index = ranked.indexWhere((e) => e.id == id);
  return index == -1 ? null : index + 1;
}
