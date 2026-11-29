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
        return daysAgo < 7;
      case _Period.month:
        return daysAgo < 31;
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Trip Records',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: PG.ink,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Daily operational run logs',
                style: TextStyle(fontSize: 11, color: PG.body),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _FilterLabel('Timeframe'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            PgChip(
              label: 'Today',
              icon: Icons.today_outlined,
              selected: _period == _Period.today,
              onTap: () => setState(() => _period = _Period.today),
            ),
            PgChip(
              label: 'This Week',
              icon: Icons.calendar_view_week_outlined,
              selected: _period == _Period.week,
              onTap: () => setState(() => _period = _Period.week),
            ),
            PgChip(
              label: 'This Month',
              icon: Icons.calendar_month_outlined,
              selected: _period == _Period.month,
              onTap: () => setState(() => _period = _Period.month),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const _FilterLabel('Shift Cycle'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            PgChip(
              label: 'All',
              icon: Icons.all_inclusive,
              selected: _shift == null,
              onTap: () => setState(() => _shift = null),
            ),
            PgChip(
              label: 'AM',
              icon: Icons.wb_sunny_outlined,
              selected: _shift == Shift.am,
              onTap: () => setState(() => _shift = Shift.am),
            ),
            PgChip(
              label: 'PM',
              icon: Icons.nights_stay_outlined,
              selected: _shift == Shift.pm,
              onTap: () => setState(() => _shift = Shift.pm),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _Stat(
                value: '${trips.length}',
                label: 'Completed',
                detail: '${trips.length} completed trips',
                icon: Icons.alt_route,
                accent: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Stat(
                value: '$passengers',
                label: 'Passengers',
                detail: '$passengers total passengers',
                icon: Icons.groups_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Trips',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: PG.ink,
          ),
        ),
        const SizedBox(height: 8),
        if (trips.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No trips recorded for this selection.',
                style: TextStyle(color: PG.muted),
              ),
            ),
          )
        else
          for (final trip in trips) _TripTile(trip: trip, now: now),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    required this.detail,
    required this.icon,
    this.accent = false,
  });

  final String value;
  final String label;
  final String detail;
  final IconData icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return PgPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: PG.body,
                  letterSpacing: 0.4,
                ),
              ),
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent ? PG.plum : PG.surfaceContainer,
                  borderRadius: BorderRadius.circular(PG.radiusSmall),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: accent ? Colors.white : PG.magenta,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: PG.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: PG.body),
          ),
        ],
      ),
    );
  }
}

class _FilterLabel extends StatelessWidget {
  const _FilterLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: PG.body,
        ),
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
        color: PG.canvas,
        borderRadius: BorderRadius.circular(PG.radius),
        border: Border.all(color: PG.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: PG.surface,
              borderRadius: BorderRadius.circular(PG.radiusSmall),
            ),
            child: const Icon(Icons.schedule, size: 20, color: PG.body),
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
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: PG.body,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    PgTag(
                      fromTerminal ? 'Terminal' : 'On street',
                      background:
                          fromTerminal ? PG.surfaceContainer : PG.surface,
                      color: fromTerminal ? PG.magenta : PG.body,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${dayLabel(trip.startedAt, now)} • ${trip.shift.label}',
                      style: const TextStyle(fontSize: 10, color: PG.muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, size: 20, color: PG.muted),
        ],
      ),
    );
  }
}
