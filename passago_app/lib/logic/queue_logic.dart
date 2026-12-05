import '../models.dart';

/// The queue rules, kept free of any screen code so they are easy to test.
///
/// The line itself remains in arrival order. Dispatch priority only considers
/// eligible drivers in the first [queueWindow] positions:
///
/// 1. Preserve the maximum-skips fairness rule.
/// 2. Prefer the lowest quota completion percentage.
/// 3. Prefer fewer passengers served.
/// 4. Prefer the earliest terminal arrival.
const int queueWindow = 3;
const int maxSkips = 2;

QueueEntry? pickNext(List<QueueEntry> line) {
  final window =
      line.where((entry) => entry.eligible).take(queueWindow).toList();
  if (window.isEmpty) return null;

  for (final entry in window) {
    if (entry.skips >= maxSkips) return entry;
  }

  var best = window.first;
  for (final entry in window.skip(1)) {
    if (entry.quotaCompletion < best.quotaCompletion) {
      best = entry;
    } else if (entry.quotaCompletion == best.quotaCompletion &&
        entry.passengers < best.passengers) {
      best = entry;
    } else if (entry.quotaCompletion == best.quotaCompletion &&
        entry.passengers == best.passengers) {
      final entryArrival = entry.arrivedAt;
      final bestArrival = best.arrivedAt;
      if (entryArrival != null &&
          bestArrival != null &&
          entryArrival.isBefore(bestArrival)) {
        best = entry;
      }
    }
  }
  return best;
}

/// Removes [id] from the line because that driver left it (loaded a
/// passenger). Every driver who was ahead in the line was skipped once.
/// Returns false if [id] is not in the line.
bool dispatch(List<QueueEntry> line, String id) {
  final index = line.indexWhere((e) => e.id == id);
  if (index == -1) return false;
  for (var i = 0; i < index; i++) {
    line[i].skips++;
  }
  line.removeAt(index);
  return true;
}

/// 1-based position in the line, or null if not in it.
int? positionOf(List<QueueEntry> line, String id) {
  final index = line.indexWhere((e) => e.id == id);
  return index == -1 ? null : index + 1;
}
