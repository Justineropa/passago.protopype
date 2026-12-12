import '../models.dart';

/// The queue rules, kept free of any screen code so they are easy to test.
///
/// The line itself is always in arrival order (a driver who takes a break
/// leaves it and rejoins at the end). A dispatch decision only looks at the
/// [dispatchWindow]: the first [queueWindow] drivers who are eligible and have
/// not yet reached their quota. Inside the window:
///
/// 1. A driver already skipped [maxSkips] times goes next (fairness guard).
/// 2. Otherwise the lowest quota completion (passengers / quota) goes next.
/// 3. Tie: fewer passengers served.
/// 4. Tie: earlier in the line (earlier arrival).
///
/// Every step is deterministic, so two phones looking at the same queue always
/// reach the same answer.
const int queueWindow = 3;
const int maxSkips = 2;

/// Whether [entry] has met its quota and so gets no dispatch priority.
bool atQuota(QueueEntry entry) => entry.quota > 0
    ? entry.passengers >= entry.quota
    : entry.quotaCompletion >= 1;

/// Compares quota completion without rounding. Uses integer cross-multiplying
/// (a.passengers / a.quota vs b.passengers / b.quota) whenever both quotas are
/// known, so 6/15 and 8/20 are never mis-ordered by floating-point error.
int compareCompletion(QueueEntry a, QueueEntry b) {
  if (a.quota > 0 && b.quota > 0) {
    return (a.passengers * b.quota).compareTo(b.passengers * a.quota);
  }
  return a.quotaCompletion.compareTo(b.quotaCompletion);
}

/// The first [queueWindow] drivers who can receive a passenger now, in line
/// order. Ineligible drivers and drivers at quota are passed over.
List<QueueEntry> dispatchWindow(List<QueueEntry> line) => line
    .where((entry) => entry.eligible && !atQuota(entry))
    .take(queueWindow)
    .toList();

/// Who goes next, or null if nobody can.
QueueEntry? pickNext(List<QueueEntry> line) {
  final window = dispatchWindow(line);
  if (window.isEmpty) return null;

  for (final entry in window) {
    if (entry.skips >= maxSkips) return entry;
  }

  var best = window.first;
  for (final entry in window.skip(1)) {
    final byCompletion = compareCompletion(entry, best);
    if (byCompletion < 0 ||
        (byCompletion == 0 && entry.passengers < best.passengers)) {
      best = entry;
    }
    // Equal on both: [best] is earlier in the line, so it stays.
  }
  return best;
}

/// The ids of drivers who are skipped when [id] leaves the line: those in the
/// dispatch window who stand ahead of [id] and have skips left to add
/// (a driver is never counted past [maxSkips]).
List<String> skippedWhenLeaving(List<QueueEntry> line, String id) {
  final index = line.indexWhere((e) => e.id == id);
  if (index == -1) return const [];
  final window = dispatchWindow(line);
  return [
    for (final entry in window)
      if (line.indexOf(entry) < index && entry.skips < maxSkips) entry.id,
  ];
}

/// Removes [id] from the line because that driver left it (loaded a
/// passenger or was dispatched), counting a skip for each driver in
/// [skippedWhenLeaving]. Returns false if [id] is not in the line.
bool dispatch(List<QueueEntry> line, String id) {
  final index = line.indexWhere((e) => e.id == id);
  if (index == -1) return false;
  final skipped = skippedWhenLeaving(line, id).toSet();
  for (final entry in line) {
    if (skipped.contains(entry.id)) entry.skips++;
  }
  line.removeAt(index);
  return true;
}

/// 1-based position in the line, or null if not in it.
int? positionOf(List<QueueEntry> line, String id) {
  final index = line.indexWhere((e) => e.id == id);
  return index == -1 ? null : index + 1;
}
