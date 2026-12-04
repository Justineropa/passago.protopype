import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Shown when a shift ends: the quota was reached, the driver ended it, or
/// the scheduled hours finished.
class ShiftSummaryScreen extends StatelessWidget {
  const ShiftSummaryScreen({super.key, required this.summary});

  final ShiftSummary summary;

  String get _title {
    switch (summary.reason) {
      case ShiftEndReason.quotaReached:
        return 'Shift Complete';
      case ShiftEndReason.manual:
        return 'Shift Ended';
      case ShiftEndReason.scheduledHours:
        return 'Scheduled Hours Finished';
    }
  }

  String get _subtitle {
    final shiftDescription =
        '${MockData.terminalName} • ${summary.shift.label} Shift';
    switch (summary.reason) {
      case ShiftEndReason.quotaReached:
        return 'You reached your daily quota • $shiftDescription';
      case ShiftEndReason.manual:
        return 'You ended your shift manually • $shiftDescription';
      case ShiftEndReason.scheduledHours:
        return 'Your shift schedule has ended • $shiftDescription';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const SizedBox(height: 24),
                      Column(
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: context.pg.successFill,
                              shape: BoxShape.circle,
                              border: Border.all(color: context.pg.border),
                            ),
                            child: Icon(
                              Icons.check_circle,
                              size: 40,
                              color: context.pg.successText,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            _title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: context.pg.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: context.pg.body,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      PgPanel(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: _SummaryMetric(
                                value: '${summary.passengers}',
                                label: 'Total Passengers',
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 56,
                              color: context.pg.border,
                            ),
                            Expanded(
                              child: _SummaryMetric(
                                value: '${summary.trips}',
                                label: 'Trips Completed',
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 56,
                              color: context.pg.border,
                            ),
                            Expanded(
                              child: _SummaryMetric(
                                value: durationLabel(summary.duration),
                                label: 'Shift Hours',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              constraints: const BoxConstraints(maxWidth: 448),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: PgButton(
                label: 'Done',
                onPressed: AppScope.of(context).dismissSummary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: context.pg.plum,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: context.pg.body),
          ),
        ],
      ),
    );
  }
}
