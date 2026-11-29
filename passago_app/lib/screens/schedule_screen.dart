import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Screen 3 of 6: Schedule Selection (AM or PM shift) and the daily quota.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  static const _minQuota = 1;
  static const _maxQuota = 99;

  late Shift _selected;
  int _quota = 10;

  @override
  void initState() {
    super.initState();
    // Pre-select the shift that is open right now.
    _selected = _isOpen(Shift.am) ? Shift.am : Shift.pm;
  }

  bool _isOpen(Shift shift) {
    final hour = DateTime.now().hour;
    return hour >= shift.startHour && hour < shift.endHour;
  }

  void _cancel() {
    AppScope.of(context).signOut();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _start() {
    AppScope.of(context).startShift(_selected, _quota);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    return Scaffold(
      appBar: pgAppBar(title: 'Schedule Selection', onBack: _cancel),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                children: [
                  Entrance(
                    delayMs: 40,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            StatusDot(color: PG.pink),
                            SizedBox(width: 6),
                            Text(
                              'SHIFT SETUP',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 0.6,
                                fontWeight: FontWeight.w600,
                                color: PG.magenta,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${greeting(DateTime.now())}, ${state.driverName}',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: PG.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Select your driving shift and passenger quota for '
                          'today.',
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: PG.body,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Entrance(
                    delayMs: 100,
                    child: PgPanel(
                      color: PG.surface,
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: PG.surfaceContainerHighest,
                              borderRadius: BorderRadius.all(
                                Radius.circular(PG.radius),
                              ),
                            ),
                            child: Icon(
                              Icons.location_on_outlined,
                              color: PG.plum,
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(MockData.terminalName,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: PG.ink,
                                    )),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Entrance(
                    delayMs: 150,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Select Shift',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: PG.ink,
                          ),
                        ),
                        Text(
                          'Tap to pick slot',
                          style: TextStyle(fontSize: 12, color: PG.body),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Entrance(
                    delayMs: 200,
                    child: _ShiftCard(
                      shift: Shift.am,
                      open: _isOpen(Shift.am),
                      selected: _selected == Shift.am,
                      onTap: () => setState(() => _selected = Shift.am),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Entrance(
                    delayMs: 250,
                    child: _ShiftCard(
                      shift: Shift.pm,
                      open: _isOpen(Shift.pm),
                      selected: _selected == Shift.pm,
                      onTap: () => setState(() => _selected = Shift.pm),
                    ),
                  ),
                  Entrance(
                    delayMs: 300,
                    child: _QuotaStepper(
                      value: _quota,
                      min: _minQuota,
                      max: _maxQuota,
                      onChanged: (v) => setState(() => _quota = v),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Entrance(delayMs: 360, child: _PolicyBox()),
                ],
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                color: PG.canvas,
                border: Border(top: BorderSide(color: PG.border)),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PgButton(
                    label: 'Start shift',
                    trailingIcon: Icons.arrow_forward,
                    onPressed: _start,
                  ),
                  PgTextButton(
                      label: 'Cancel and return to login', onPressed: _cancel),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShiftCard extends StatelessWidget {
  const _ShiftCard({
    required this.shift,
    required this.open,
    required this.selected,
    required this.onTap,
  });

  final Shift shift;
  final bool open;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(PG.radius);
    return Material(
      color: PG.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: PG.border),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: selected ? PG.magenta : PG.surfaceContainerHighest,
                  shape: BoxShape.circle,
                  border: selected ? null : Border.all(color: PG.border),
                ),
                child: selected
                    ? const Icon(Icons.check, size: 15, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${shift.label} Shift',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                            color: PG.ink,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          shift == Shift.am
                              ? Icons.wb_sunny_outlined
                              : Icons.nights_stay_outlined,
                          size: 18,
                          color: selected ? PG.magenta : PG.body,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shift.hours,
                      style: const TextStyle(fontSize: 14, color: PG.body),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PgTag(
                open ? 'Available' : 'Scheduled',
                background:
                    open ? PG.surfaceContainer : PG.surfaceContainerHigh,
                color: open ? PG.magenta : PG.body,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuotaStepper extends StatelessWidget {
  const _QuotaStepper({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget stepButton(
      IconData icon,
      String label,
      VoidCallback? onTap, {
      bool primary = false,
    }) {
      return SizedBox(
        width: 48,
        height: 48,
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            padding: EdgeInsets.zero,
            foregroundColor: primary ? Colors.white : PG.body,
            backgroundColor: primary ? PG.plum : PG.surfaceContainerHighest,
            disabledForegroundColor: PG.muted,
            disabledBackgroundColor: PG.surfaceContainerHighest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(PG.radiusSmall),
            ),
          ),
          child: Icon(icon, semanticLabel: label),
        ),
      );
    }

    return PgPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Daily passenger quota',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: PG.ink,
                ),
              ),
              Row(
                children: [
                  Icon(Icons.flag_outlined, size: 16, color: PG.magenta),
                  SizedBox(width: 4),
                  Text(
                    'Target',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: PG.magenta,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: PG.surface,
              border: Border.all(color: PG.border),
              borderRadius: BorderRadius.circular(PG.radius),
            ),
            child: Row(
              children: [
                stepButton(
                  Icons.remove,
                  'Lower quota',
                  value > min ? () => onChanged(value - 1) : null,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '$value',
                        style: const TextStyle(
                          fontSize: 26,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: PG.ink,
                        ),
                      ),
                      const Text(
                        'passengers',
                        style: TextStyle(fontSize: 11, color: PG.body),
                      ),
                    ],
                  ),
                ),
                stepButton(
                  Icons.add,
                  'Raise quota',
                  value < max ? () => onChanged(value + 1) : null,
                  primary: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: PG.body),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'You can raise your quota during the shift, but not lower '
                  'it. Your shift ends when you reach it.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: PG.body,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PolicyBox extends StatelessWidget {
  const _PolicyBox();

  @override
  Widget build(BuildContext context) {
    return const PgPanel(
      color: Color(0x66FFD8EB),
      borderColor: PG.border,
      padding: EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: PG.magenta,
              borderRadius: BorderRadius.all(Radius.circular(PG.radiusSmall)),
            ),
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(Icons.groups_outlined, size: 20, color: Colors.white),
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Policy notice',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: PG.body,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Drivers with fewer passengers are prioritized.',
                  style: TextStyle(fontSize: 12, height: 1.4, color: PG.body),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
