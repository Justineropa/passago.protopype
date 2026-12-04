import 'package:flutter/material.dart';

import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

enum _Period { today, week, month }

/// Screen 6 of 6: Trip Records.
class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  _Period _period = _Period.today;
  Shift? _shift; // null = all shifts

  bool _inPeriod(TripRecord trip, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(
      trip.startedAt.year,
      trip.startedAt.month,
      trip.startedAt.day,
    );
    final daysAgo = today.difference(day).inDays;
    switch (_period) {
      case _Period.today:
        return daysAgo == 0;
      case _Period.week:
        return daysAgo >= 0 && daysAgo < 7;
      case _Period.month:
        return daysAgo >= 0 && daysAgo < 31;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final now = DateTime.now();

    final trips = state.trips
        .where((t) => _inPeriod(t, now))
        .where((t) => _shift == null || t.shift == _shift)
        .toList();
    final passengers = trips.fold<int>(0, (sum, t) => sum + t.passengers);
    final totalDuration = trips.fold<Duration>(
      Duration.zero,
      (total, trip) => total + Duration(minutes: trip.minutes),
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Trip Records',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: context.pg.ink,
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              PgChip(
                label: 'Today',
                selected: _period == _Period.today,
                onTap: () => setState(() => _period = _Period.today),
              ),
              const SizedBox(width: 8),
              PgChip(
                label: 'This Week',
                selected: _period == _Period.week,
                onTap: () => setState(() => _period = _Period.week),
              ),
              const SizedBox(width: 8),
              PgChip(
                label: 'This Month',
                selected: _period == _Period.month,
                onTap: () => setState(() => _period = _Period.month),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              PgChip(
                label: 'All shifts',
                selected: _shift == null,
                onTap: () => setState(() => _shift = null),
              ),
              const SizedBox(width: 8),
              PgChip(
                label: 'AM',
                selected: _shift == Shift.am,
                onTap: () => setState(() => _shift = Shift.am),
              ),
              const SizedBox(width: 8),
              PgChip(
                label: 'PM',
                selected: _shift == Shift.pm,
                onTap: () => setState(() => _shift = Shift.pm),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PgPanel(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: _SummaryMetric(
                  label: 'Passengers',
                  value: '$passengers',
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  label: 'Trips',
                  value: '${trips.length}',
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  label: 'Shift hours',
                  value: durationLabel(totalDuration),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Trips',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.pg.ink,
                ),
              ),
            ),
            Text(
              '${trips.length}',
              style: TextStyle(fontSize: 13, color: context.pg.body),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (trips.isEmpty)
          PgPanel(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: context.pg.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.receipt_long_outlined,
                    color: context.pg.body,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'No records yet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: context.pg.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Completed trips from your shifts will appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: context.pg.body,
                  ),
                ),
              ],
            ),
          )
        else
          for (final trip in trips) _TripTile(trip: trip, now: now),
      ],
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: context.pg.surface,
        borderRadius: BorderRadius.circular(PG.radiusSmall),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: context.pg.ink,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: context.pg.body),
          ),
        ],
      ),
    );
  }
}

class _TripTile extends StatelessWidget {
  const _TripTile({required this.trip, required this.now});

  final TripRecord trip;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final fromTerminal = trip.origin == TripOrigin.terminal;
    final plural = trip.passengers == 1 ? 'passenger' : 'passengers';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.pg.canvas,
        borderRadius: BorderRadius.circular(PG.radius),
        border: Border.all(color: context.pg.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: context.pg.surface,
              borderRadius: BorderRadius.circular(PG.radiusSmall),
            ),
            child: Icon(Icons.schedule, size: 20, color: context.pg.body),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${timeLabel(trip.startedAt)}  •  '
                  '${trip.passengers} $plural  •  ${trip.minutes} min',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: context.pg.body,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    PgTag(
                      fromTerminal ? 'Terminal' : 'On street',
                      background: fromTerminal
                          ? context.pg.surfaceContainer
                          : context.pg.surface,
                      color:
                          fromTerminal ? context.pg.magenta : context.pg.body,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${dayLabel(trip.startedAt, now)} • ${trip.shift.label}',
                      style: TextStyle(fontSize: 10, color: context.pg.muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, size: 20, color: context.pg.muted),
        ],
      ),
    );
  }
}
