import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  late final TextEditingController _quotaController;
  bool _quotaInputInvalid = false;

  @override
  void initState() {
    super.initState();
    _quotaController = TextEditingController(text: '$_value');
  }

  @override
  void dispose() {
    _quotaController.dispose();
    super.dispose();
  }

  void _onQuotaInputChanged(String input) {
    final value = int.tryParse(input);
    setState(() {
      _quotaInputInvalid =
          value == null || value < widget.current || value > _max;
      if (value != null && !_quotaInputInvalid) _value = value;
    });
  }

  void _setQuota(int value) {
    setState(() {
      _value = value;
      _quotaInputInvalid = false;
      _quotaController.value = TextEditingValue(
        text: '$value',
        selection: TextSelection.collapsed(offset: '$value'.length),
      );
    });
  }

  Widget _stepButton(IconData icon, String label, VoidCallback? onTap) {
    return SizedBox(
      width: 56,
      height: 56,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          foregroundColor: icon == Icons.add
              ? Theme.of(context).colorScheme.onPrimary
              : context.pg.body,
          backgroundColor: icon == Icons.add
              ? context.pg.plum
              : context.pg.surfaceContainerHigh,
          disabledForegroundColor: context.pg.muted,
          disabledBackgroundColor: context.pg.surfaceContainerHigh,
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
    final changed = _value > widget.current && !_quotaInputInvalid;

    return SingleChildScrollView(
      child: Padding(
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
                  color: context.pg.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                StatusDot(color: context.pg.magenta, size: 7),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Raise daily quota',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: context.pg.ink,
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: context.pg.surfaceContainer,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      size: 18,
                      color: context.pg.magenta,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Current quota: ${widget.current} passengers',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: context.pg.ink,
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
                            ? () => _setQuota(_value - 1)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Column(
                        children: [
                          SizedBox(
                            width: 84,
                            height: 56,
                            child: TextField(
                              controller: _quotaController,
                              onChanged: _onQuotaInputChanged,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: context.pg.plum,
                              ),
                              decoration: InputDecoration(
                                labelText: 'Quota',
                                contentPadding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                border: OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.circular(PG.radius),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'PASSENGERS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: context.pg.body,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      _stepButton(
                        Icons.add,
                        'Raise new quota',
                        _value < _max ? () => _setQuota(_value + 1) : null,
                      ),
                    ],
                  ),
                  if (_quotaInputInvalid)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Enter a value from ${widget.current} to $_max.',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error),
                      ),
                    ),
                  if (changed) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: context.pg.tint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'New quota: $_value passengers',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.pg.magenta,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            PgPanel(
              color: context.pg.surface,
              borderColor: context.pg.surface,
              padding: EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: context.pg.magenta),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'You can raise your quota during the shift, but not lower '
                      'it. Your shift ends when you reach it.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: context.pg.body,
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
      ),
    );
  }
}
