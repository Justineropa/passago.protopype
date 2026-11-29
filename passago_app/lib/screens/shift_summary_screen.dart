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
        return 'Quota reached';
      case ShiftEndReason.manual:
        return 'Shift ended';
      case ShiftEndReason.scheduledHours:
        return 'Shift ended';
    }
  }

  String get _subtitle {
    switch (summary.reason) {
      case ShiftEndReason.quotaReached:
        return 'You reached your daily quota. Your shift is complete.';
      case ShiftEndReason.manual:
        return 'You ended your shift.';
      case ShiftEndReason.scheduledHours:
        return 'Your scheduled shift hours are finished.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final percent = summary.quota == 0
        ? 0
        : (summary.passengers * 100 / summary.quota).round();
    final progress = summary.quota == 0
        ? 0.0
        : (summary.passengers / summary.quota).clamp(0.0, 1.0).toDouble();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const PgWordmark(height: 32),
                      const PgTag(
                        'Off Duty',
                        background: PG.surfaceContainer,
                        color: PG.body,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: PG.plum,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          summary.reason == ShiftEndReason.quotaReached
                              ? Icons.check
                              : Icons.flag_outlined,
                          size: 36,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: PG.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _subtitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: PG.body,
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(top: 14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: PG.canvas,
                          border: Border.all(color: PG.border),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${summary.driverName} • Body No. ${summary.bodyNo} '
                          '• ${summary.shift.label} shift • '
                          '${MockData.terminalName}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: PG.body,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _Stat(
                          value: '${summary.passengers}',
                          label: 'Total passengers',
                          icon: Icons.groups_outlined,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Stat(
                          value: '${summary.trips}',
                          label: 'Completed trips',
                          icon: Icons.alt_route,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Stat(
                          value: durationLabel(summary.duration),
                          label: 'Shift duration',
                          icon: Icons.timer_outlined,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  PgPanel(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.verified_outlined,
                              size: 18,
                              color: PG.magenta,
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Daily target quota',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: PG.ink,
                                ),
                              ),
                            ),
                            Text(
                              '$percent%',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: PG.magenta,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(PG.radiusSmall),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 8,
                            backgroundColor: PG.surfaceContainer,
                            color: PG.magenta,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${summary.passengers} of ${summary.quota} '
                              'passengers served',
                              style: const TextStyle(
                                fontSize: 11,
                                color: PG.body,
                              ),
                            ),
                            Text(
                              summary.reason == ShiftEndReason.quotaReached
                                  ? 'Quota reached'
                                  : 'Shift complete',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: PG.magenta,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const PgPanel(
                    color: PG.surface,
                    borderColor: PG.borderSoft,
                    padding: EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 20,
                          color: PG.magenta,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Drivers with fewer completed trips are '
                            'prioritized in queue ranking for the next '
                            'operational window.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: PG.body,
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
              decoration: const BoxDecoration(
                color: PG.canvas,
                border: Border(top: BorderSide(color: PG.border)),
              ),
              padding: const EdgeInsets.all(16),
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

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    required this.icon,
  });

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return PgPanel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.only(bottom: 6),
            decoration: const BoxDecoration(
              color: PG.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: PG.magenta),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: PG.ink,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: PG.body),
          ),
        ],
      ),
    );
  }
}
