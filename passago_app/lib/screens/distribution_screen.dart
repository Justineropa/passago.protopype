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
    final position = state.myPosition;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PgPanel(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const StatusDot(color: PG.pink, size: 10),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  MockData.terminalName,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: PG.ink,
                  ),
                ),
              ),
              const Text(
                'Live Queue',
                style: TextStyle(fontSize: 12, color: PG.body),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.sync, size: 18, color: PG.magenta),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PgPanel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PgTag(
                'Drivers with fewer passengers are prioritized.',
                background: PG.tint,
                color: PG.magenta,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PG.surface,
                  border: Border.all(color: PG.borderSoft),
                  borderRadius: BorderRadius.circular(PG.radius),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.balance,
                      size: 22,
                      color: PG.magenta,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Queue dispatch rule',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: PG.plum,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Among the first $queueWindow drivers, the one '
                            'with the fewest passengers goes next.',
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: PG.body,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (position == null) ...[
          const SizedBox(height: 12),
          const Text(
            'You are not in the queue. Join from the Dashboard.',
            style: TextStyle(fontSize: 13, color: PG.body),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                'Tricycle Dispatch Line',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: PG.ink,
                ),
              ),
            ),
            PgTag(
              '${line.length} in line',
              background: PG.surfaceContainerHigh,
              color: PG.body,
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Arrival sequence',
          style: TextStyle(fontSize: 11, color: PG.muted),
        ),
        const SizedBox(height: 10),
        if (line.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child:
                  Text('The line is empty.', style: TextStyle(color: PG.muted)),
            ),
          )
        else
          for (var i = 0; i < line.length; i++)
            _DriverRow(
              rank: i + 1,
              entry: line[i],
              isNext: next != null && next.id == line[i].id,
              eligible: i < queueWindow,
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
        color: PG.canvas,
        borderRadius: BorderRadius.circular(PG.radius),
        border: Border.all(
          color: isNext ? PG.magenta : PG.borderSoft,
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
                  ? PG.tint
                  : entry.isMe
                      ? PG.plum
                      : PG.surface,
              borderRadius: BorderRadius.circular(PG.radius),
              border: isNext || entry.isMe
                  ? null
                  : Border.all(color: PG.borderSoft),
            ),
            child: Text(
              '#$rank',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: isNext
                    ? PG.magenta
                    : entry.isMe
                        ? Colors.white
                        : PG.ink,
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
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: PG.ink,
                        ),
                      ),
                    ),
                    if (entry.isMe) ...[
                      const SizedBox(width: 6),
                      const PgTag(
                        'You',
                        background: PG.plum,
                        color: Colors.white,
                      ),
                    ],
                    if (isNext) ...[
                      const SizedBox(width: 6),
                      const PgTag(
                        'Next',
                        background: PG.magenta,
                        color: Colors.white,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Body No. ${entry.bodyNo} • ${entry.passengers} passengers '
                  'this shift',
                  style: const TextStyle(fontSize: 11, color: PG.body),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PgTag(
            eligible ? 'Top 3 eligible' : 'In queue',
            background: isNext ? PG.tint : PG.surface,
            color: isNext ? PG.magenta : PG.muted,
          ),
        ],
      ),
    );
  }
}
