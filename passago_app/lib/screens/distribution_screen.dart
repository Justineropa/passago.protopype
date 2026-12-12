import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../logic/queue_logic.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Screen 5 of 6: Passenger Distribution.
///
/// Shows the terminal line in ARRIVAL order. Among the first three drivers,
/// the one with the fewest passengers is marked "Next". The app only shows
/// this. It cannot control who gets a passenger, especially passengers who
/// hail a tricycle on the road.
class DistributionScreen extends StatelessWidget {
  const DistributionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final line = state.line;
    final next = state.nextInLine;
    final window = dispatchWindow(line).map((e) => e.id).toSet();
    final position = state.myPosition;
    final shiftLabel = state.shift?.label;
    final (assignmentTitle, assignmentDetail) = switch (state.phase) {
      DriverPhase.inQueue => ('Waiting in queue', 'Waiting for next dispatch'),
      DriverPhase.onTrip => ('On a trip', 'Passenger trip in progress'),
      DriverPhase.onBreak => ('On break', 'You are not in the queue right now'),
      DriverPhase.idle => (
          'No active passenger assignment',
          'Waiting for next dispatch',
        ),
    };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 18,
                color: context.pg.body,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${MockData.terminalName}'
                  '${shiftLabel == null ? '' : ' • $shiftLabel Shift'}',
                  style: TextStyle(fontSize: 13, color: context.pg.body),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        PgPanel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: context.pg.surface,
                      borderRadius: BorderRadius.circular(PG.radius),
                    ),
                    child: Icon(
                      state.phase == DriverPhase.onTrip
                          ? Icons.local_taxi_outlined
                          : Icons.hourglass_empty,
                      color: context.pg.plum,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          assignmentTitle,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: context.pg.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          assignmentDetail,
                          style: TextStyle(
                            fontSize: 14,
                            color: context.pg.body,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Material(
                color: context.pg.surface,
                borderRadius: BorderRadius.circular(PG.radius),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                  childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  title: Text(
                    'How priority works',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: context.pg.ink,
                    ),
                  ),
                  leading: Icon(Icons.info_outline, color: context.pg.magenta),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Drivers are queued in arrival order. Among the first '
                        '$queueWindow eligible drivers who have not reached '
                        'their quota, PassaGo prioritizes the lowest quota '
                        'completion percentage, then fewer passengers, then '
                        'earliest arrival. A driver skipped $maxSkips times '
                        'goes next. Taking a break means leaving the queue '
                        'and rejoining at the end.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: context.pg.body,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PgPanel(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          child: Text(
            '${line.length} ${line.length == 1 ? 'driver' : 'drivers'} '
            'waiting in line',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: context.pg.ink,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Priority Queue',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: context.pg.ink,
                ),
              ),
            ),
            PgTag(
              '${line.length} in line',
              background: context.pg.surfaceContainerHigh,
              color: context.pg.body,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          position == null
              ? 'You are not currently in the queue. Join from the Dashboard.'
              : 'Your position: $position',
          style: TextStyle(fontSize: 12, color: context.pg.body),
        ),
        const SizedBox(height: 12),
        if (line.isEmpty)
          PgPanel(
            padding: const EdgeInsets.all(24),
            color: context.pg.canvas,
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: context.pg.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.local_taxi_outlined,
                    color: context.pg.body,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'No drivers in queue yet',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: context.pg.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Drivers at this terminal will appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: context.pg.body),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < line.length; i++)
            _DriverRow(
              rank: i + 1,
              entry: line[i],
              isNext: next != null && next.id == line[i].id,
              eligible: window.contains(line[i].id),
            ),
      ],
    );
  }
}

class _DriverRow extends StatelessWidget {
  const _DriverRow({
    required this.rank,
    required this.entry,
    required this.isNext,
    required this.eligible,
  });

  final int rank;
  final QueueEntry entry;
  final bool isNext;
  final bool eligible;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.pg.canvas,
        borderRadius: BorderRadius.circular(PG.radius),
        border: Border.all(
          color: isNext ? context.pg.magenta : context.pg.borderSoft,
          width: isNext ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isNext
                  ? context.pg.tint
                  : entry.isMe
                      ? context.pg.plum
                      : context.pg.surface,
              borderRadius: BorderRadius.circular(PG.radius),
              border: isNext || entry.isMe
                  ? null
                  : Border.all(color: context.pg.borderSoft),
            ),
            child: Text(
              '#$rank',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: isNext
                    ? context.pg.magenta
                    : entry.isMe
                        ? Theme.of(context).colorScheme.onPrimary
                        : context.pg.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: context.pg.ink,
                        ),
                      ),
                    ),
                    if (entry.isMe) ...[
                      const SizedBox(width: 6),
                      PgTag(
                        'You',
                        background: context.pg.plum,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ],
                    if (isNext) ...[
                      const SizedBox(width: 6),
                      PgTag(
                        'Next',
                        background: context.pg.magenta,
                        color: Theme.of(context).colorScheme.onSecondary,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Body No. ${entry.bodyNo} â€¢ ${entry.passengers} passengers '
                  'this shift',
                  style: TextStyle(fontSize: 11, color: context.pg.body),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PgTag(
            eligible ? 'Top 3 eligible' : 'In queue',
            background: isNext ? context.pg.tint : context.pg.surface,
            color: isNext ? context.pg.magenta : context.pg.muted,
          ),
        ],
      ),
    );
  }
}
