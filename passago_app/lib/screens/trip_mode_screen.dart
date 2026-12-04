import 'package:flutter/material.dart';

import '../services/passenger_button_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/raise_quota_sheet.dart';

/// Trip mode: shown automatically from the first passenger registration until
/// the driver ends the trip. Only the essentials are available: the passenger
/// count, +1, and a press-and-hold End trip button. No navigation, no
/// settings, no back button.
///
/// NOTE: this does not detect whether the vehicle is moving. The warning and
/// the hold-to-end button reduce accidental taps, but it is not a full
/// safety lock (GPS speed detection is listed as future work).
class TripModeScreen extends StatelessWidget {
  const TripModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final connected = state.connection == ButtonConnection.connected;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Text(
          'Trip Mode',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.pg.plum,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: PgTag(
                'On Trip',
                background: context.pg.tint,
                color: context.pg.plum,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              children: [
                PgPanel(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(
                          scale: Tween<double>(begin: 0.9, end: 1)
                              .animate(animation),
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        ),
                        child: Text(
                          '${state.tripPassengers}',
                          key: ValueKey<int>(state.tripPassengers),
                          style: TextStyle(
                            fontSize: 64,
                            height: 1.12,
                            fontWeight: FontWeight.w700,
                            color: context.pg.plum,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Text(
                        'passengers onboard',
                        style: TextStyle(
                          fontSize: 16,
                          color: context.pg.body,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Divider(color: context.pg.borderSoft, height: 1),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Daily Quota',
                            style: TextStyle(
                              fontSize: 13,
                              color: context.pg.body,
                            ),
                          ),
                          Text(
                            '${state.shiftPassengers} / ${state.quota} passengers',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.pg.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: LinearProgressIndicator(
                          value: state.quota == 0
                              ? 0
                              : (state.shiftPassengers / state.quota)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                          minHeight: 10,
                          backgroundColor: context.pg.surfaceContainerHigh,
                          color: context.pg.magenta,
                        ),
                      ),
                      if (state.quotaReached) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () =>
                                showRaiseQuotaSheet(context, state),
                            child: const Text('Raise Quota'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: context.pg.surface,
                          border: Border.all(color: context.pg.borderSoft),
                          borderRadius: BorderRadius.circular(PG.radius),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              connected
                                  ? Icons.bluetooth_connected
                                  : Icons.bluetooth_disabled,
                              color: context.pg.magenta,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    connected
                                        ? 'Clicker: Connected'
                                        : 'Clicker: Not paired',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: context.pg.ink,
                                    ),
                                  ),
                                  Text(
                                    connected
                                        ? 'Short press counts; hold 1s, then '
                                            '2s to end trip'
                                        : 'Use +1 to count passengers',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.pg.body,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              state.batteryPercent == null
                                  ? '--'
                                  : '${state.batteryPercent}%',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.pg.body,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                PgButton(
                  label: '+1 Passenger',
                  icon: Icons.person_add_alt_1,
                  height: 56,
                  onPressed: () => state.registerPassenger(fromButton: false),
                ),
                const SizedBox(height: 8),
                if (state.quotaReached)
                  PgPanel(
                    color: context.pg.tint,
                    borderColor: context.pg.tint,
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Daily passenger quota reached. Your shift will finish '
                      'when this trip ends.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: context.pg.ink,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                _HoldToEndButton(onComplete: state.endTrip),
                const SizedBox(height: 8),
                Text(
                  'Stop the vehicle before ending the trip.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: context.pg.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Must be held for two seconds. Letting go early cancels, so the trip cannot
/// be ended by an accidental tap.
class _HoldToEndButton extends StatefulWidget {
  const _HoldToEndButton({required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<_HoldToEndButton> createState() => _HoldToEndButtonState();
}

class _HoldToEndButtonState extends State<_HoldToEndButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
    reverseDuration: const Duration(milliseconds: 250),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _controller.reset();
        widget.onComplete();
      }
    });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'End trip. Press and hold for 2 seconds.',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _controller.forward(),
        onTapUp: (_) => _controller.reverse(),
        onTapCancel: () => _controller.reverse(),
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            color: context.pg.magenta,
            borderRadius: BorderRadius.circular(PG.radius),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: _controller.value,
                      heightFactor: 1,
                      child: ColoredBox(color: context.pg.plum),
                    ),
                  ),
                ),
              ),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.flag_outlined,
                      size: 22,
                      color: Theme.of(context).colorScheme.onSecondary,
                    ),
                    const SizedBox(width: 10),
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _controller.value > 0.5
                                ? 'Keep holding...'
                                : 'Hold to End Trip',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onSecondary,
                            ),
                          ),
                          Text(
                            'Hold for 2 seconds to finalize',
                            style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context).colorScheme.onSecondary,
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
      ),
    );
  }
}
