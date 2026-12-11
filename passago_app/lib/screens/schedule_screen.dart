import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  late final TextEditingController _quotaController;
  int _quota = 10;
  bool _quotaInputInvalid = false;

  @override
  void initState() {
    super.initState();
    _quotaController = TextEditingController(text: '$_quota');
    // Pre-select the shift that is open right now.
    _selected = _isOpen(Shift.am) ? Shift.am : Shift.pm;
  }

  @override
  void dispose() {
    _quotaController.dispose();
    super.dispose();
  }

  bool _isOpen(Shift shift) {
    final hour = DateTime.now().hour;
    return hour >= shift.startHour && hour < shift.endHour;
  }

  Future<void> _cancel() async {
    try {
      await AppScope.of(context).signOut();
    } catch (error) {
      if (mounted) {
        showInfoSnack(context, 'Could not complete sign-out: $error');
      }
    }
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  void _start() {
    if (_quotaInputInvalid) return;
    AppScope.of(context).startShift(_selected, _quota);
  }

  void _onQuotaInputChanged(String input) {
    final value = int.tryParse(input);
    setState(() {
      _quotaInputInvalid =
          value == null || value < _minQuota || value > _maxQuota;
      if (value != null && !_quotaInputInvalid) _quota = value;
    });
  }

  void _setQuota(int value) {
    setState(() {
      _quota = value;
      _quotaInputInvalid = false;
      _quotaController.value = TextEditingValue(
        text: '$value',
        selection: TextSelection.collapsed(offset: '$value'.length),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    return Scaffold(
      appBar: pgAppBar(
        context,
        title: 'STEP 2 OF 2',
        showLogo: false,
        onBack: _cancel,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                children: [
                  Text(
                    '${greeting(DateTime.now())}, ${state.driverName}',
                    style: TextStyle(
                      fontSize: 28,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: context.pg.ink,
                    ),
                  ),
                  const SizedBox(height: 20),
                  PgPanel(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: context.pg.tint,
                            borderRadius: BorderRadius.circular(PG.radiusSmall),
                          ),
                          child: Icon(
                            Icons.location_on_outlined,
                            color: context.pg.plum,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Assigned terminal',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.pg.body,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                MockData.terminalName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: context.pg.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Available shifts',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: context.pg.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ShiftCard(
                    shift: Shift.am,
                    open: _isOpen(Shift.am),
                    selected: _selected == Shift.am,
                    onTap: () => setState(() => _selected = Shift.am),
                  ),
                  const SizedBox(height: 12),
                  _ShiftCard(
                    shift: Shift.pm,
                    open: _isOpen(Shift.pm),
                    selected: _selected == Shift.pm,
                    onTap: () => setState(() => _selected = Shift.pm),
                  ),
                  const SizedBox(height: 20),
                  _QuotaStepper(
                    value: _quota,
                    min: _minQuota,
                    max: _maxQuota,
                    controller: _quotaController,
                    inputInvalid: _quotaInputInvalid,
                    onInputChanged: _onQuotaInputChanged,
                    onChanged: _setQuota,
                  ),
                  const SizedBox(height: 12),
                  PgPanel(
                    color: context.pg.surface,
                    borderColor: context.pg.surface,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 20,
                          color: context.pg.body,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Passenger counts reset at the start of each '
                            'shift. Drivers with fewer passengers served are '
                            'offered the next passengers first.',
                            style: TextStyle(
                              fontSize: 12,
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
            Container(
              decoration: BoxDecoration(
                color: context.pg.canvas,
                border: Border(top: BorderSide(color: context.pg.border)),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: PgButton(
                label: 'Start Shift',
                height: 52,
                onPressed: _quotaInputInvalid ? null : _start,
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
      color: context.pg.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? context.pg.magenta : context.pg.borderSoft,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color:
                      selected ? context.pg.tint : context.pg.surfaceContainer,
                  borderRadius: BorderRadius.circular(PG.radiusSmall),
                ),
                child: selected
                    ? Icon(
                        shift == Shift.am ? Icons.wb_sunny : Icons.nights_stay,
                        size: 22,
                        color: context.pg.magenta,
                      )
                    : Icon(
                        shift == Shift.am
                            ? Icons.wb_sunny_outlined
                            : Icons.nights_stay_outlined,
                        size: 22,
                        color: context.pg.body,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${shift.label} Shift',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: context.pg.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shift.hours,
                      style: TextStyle(fontSize: 14, color: context.pg.body),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PgTag(
                open ? 'Available' : 'Scheduled',
                background:
                    open ? context.pg.tint : context.pg.surfaceContainer,
                color: open ? context.pg.magenta : context.pg.body,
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
    required this.controller,
    required this.inputInvalid,
    required this.onInputChanged,
    required this.onChanged,
  });

  final int value;
  final int min;
  final int max;
  final TextEditingController controller;
  final bool inputInvalid;
  final ValueChanged<String> onInputChanged;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget stepButton(
      IconData icon,
      String label,
      VoidCallback? onTap,
    ) {
      return SizedBox(
        width: 48,
        height: 48,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            foregroundColor: context.pg.plum,
            side: BorderSide(color: context.pg.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(PG.radius),
            ),
          ),
          child: Icon(icon, semanticLabel: label),
        ),
      );
    }

    return PgPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Daily passenger quota',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: context.pg.ink,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Enter $min-$max passengers',
                  style: TextStyle(fontSize: 14, color: context.pg.body),
                ),
              ),
              stepButton(
                Icons.remove,
                'Decrease passenger quota',
                value > min ? () => onChanged(value - 1) : null,
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 76,
                height: 48,
                child: TextField(
                  controller: controller,
                  onChanged: onInputChanged,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    labelText: 'Quota',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(PG.radius),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              stepButton(
                Icons.add,
                'Increase passenger quota',
                value < max ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
          if (inputInvalid)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Enter a value from $min to $max.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
