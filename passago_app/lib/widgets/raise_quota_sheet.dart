import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import 'common.dart';

/// Bottom sheet for raising the quota during a shift. It can only go up.
Future<void> showRaiseQuotaSheet(BuildContext context, AppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _RaiseQuotaSheet(
      current: state.quota,
      onSave: (value) {
        state.raiseQuota(value);
        Navigator.of(sheetContext).pop();
      },
      onCancel: () => Navigator.of(sheetContext).pop(),
    ),
  );
}

class _RaiseQuotaSheet extends StatefulWidget {
  const _RaiseQuotaSheet({
    required this.current,
    required this.onSave,
    required this.onCancel,
  });

  final int current;
  final ValueChanged<int> onSave;
  final VoidCallback onCancel;

  @override
  State<_RaiseQuotaSheet> createState() => _RaiseQuotaSheetState();
}

class _RaiseQuotaSheetState extends State<_RaiseQuotaSheet> {
  static const _max = 99;
  late int _value = widget.current;

  Widget _stepButton(IconData icon, String label, VoidCallback? onTap) {
    return SizedBox(
      width: 56,
      height: 56,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          foregroundColor: icon == Icons.add ? Colors.white : PG.body,
          backgroundColor:
              icon == Icons.add ? PG.plum : PG.surfaceContainerHigh,
          disabledForegroundColor: PG.muted,
          disabledBackgroundColor: PG.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PG.radius),
          ),
        ),
        child: Icon(icon, semanticLabel: label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final changed = _value > widget.current;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 4,
              decoration: BoxDecoration(
                color: PG.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const StatusDot(color: PG.magenta, size: 7),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Raise daily quota',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: PG.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: widget.onCancel,
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: PG.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.verified_outlined,
                    size: 18,
                    color: PG.magenta,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Current quota: ${widget.current} passengers',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: PG.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _stepButton(
                      Icons.remove,
                      'Lower new quota',
                      _value > widget.current
                          ? () => setState(() => _value--)
                          : null,
                    ),
                    const SizedBox(width: 24),
                    Column(
                      children: [
                        Text(
                          '$_value',
                          style: const TextStyle(
                            fontSize: 48,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                            color: PG.plum,
                          ),
                        ),
                        const Text(
                          'PASSENGERS',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                            color: PG.body,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 24),
                    _stepButton(
                      Icons.add,
                      'Raise new quota',
                      _value < _max ? () => setState(() => _value++) : null,
                    ),
                  ],
                ),
                if (changed) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: PG.tint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'New quota: $_value passengers',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: PG.magenta,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const PgPanel(
            color: PG.surface,
            borderColor: PG.surface,
            padding: EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: PG.magenta),
                SizedBox(width: 8),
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
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PgButton(
                  label: 'Cancel',
                  outlined: true,
                  height: 48,
                  onPressed: widget.onCancel,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: PgButton(
                  label: 'Save new quota',
                  icon: Icons.check_circle_outline,
                  height: 48,
                  onPressed: changed ? () => widget.onSave(_value) : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
