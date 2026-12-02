import 'package:flutter/material.dart';

import '../models.dart';
import '../services/passenger_button_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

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
      appBar: pgAppBar(title: 'Trip mode'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            PgPanel(
              color: PG.surface,
              borderColor: PG.surface,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const StatusDot(color: PG.magenta, size: 10),
                      const SizedBox(width: 8),
                      const Text(
                        'TRIP IN PROGRESS',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                          color: PG.magenta,
                        ),
                      ),
                      const Spacer(),
                      PgTag(
                        '${state.shift?.label ?? ''} shift',
                        background: PG.canvas,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${state.driverName}  •  Body No. ${state.driverBodyNo}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: PG.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const _SafetyBanner(),
            const SizedBox(height: 12),
            PgPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.groups_outlined,
                              size: 22, color: PG.magenta),
                          SizedBox(width: 8),
                          Text(
                            'Current Passengers',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: PG.body,
                            ),
                          ),
                        ],
                      ),
                      PgTag(
                        'Max cap: ${state.quota}',
                        background: PG.surfaceContainer,
                      ),
                    ],
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale:
                          Tween<double>(begin: 0.85, end: 1).animate(animation),
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Text(
                      '${state.tripPassengers}',
                      key: ValueKey<int>(state.tripPassengers),
                      style: const TextStyle(
                        fontSize: 88,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: PG.ink,
                      ),
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(PG.radiusSmall),
                    child: LinearProgressIndicator(
                      value: state.quota == 0
                          ? 0
                          : (state.shiftPassengers / state.quota)
                              .clamp(0.0, 1.0)
                              .toDouble(),
                      minHeight: 8,
                      backgroundColor: PG.surfaceContainer,
                      color: PG.magenta,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Capacity quota',
                        style: TextStyle(fontSize: 11, color: PG.body),
                      ),
                      Text(
                        '${state.shiftPassengers} / ${state.quota}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: PG.magenta,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  PgTag(
                    connected
                        ? 'Bluetooth handlebar button active'
                        : 'Count passengers with +1',
                    background: PG.surfaceContainer,
                    color: PG.body,
                  ),
                  if (connected)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Short press adds a passenger. Hold the handlebar '
                        'button for 2 seconds to end the trip.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: PG.body),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            PgButton(
              label: '+1 Passenger',
              icon: Icons.person_add_alt_1,
              background: PG.magenta,
              height: 72,
              onPressed: () => state.registerPassenger(fromButton: false),
            ),
            if (state.quotaReached) ...[
              const SizedBox(height: 14),
              const PgPanel(
                color: PG.tint,
                borderColor: PG.magenta,
                padding: EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.flag_outlined, color: PG.magenta),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'You reached your quota. Your shift ends after this '
                        'trip.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: PG.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            _HoldToEndButton(onComplete: state.endTrip),
            const SizedBox(height: 8),
            const Text(
              'Stop the vehicle before ending the trip.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: PG.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _SafetyBanner extends StatelessWidget {
  const _SafetyBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PG.dangerFill,
        borderRadius: BorderRadius.circular(PG.radius),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0x26BA1A1A),
              shape: BoxShape.circle,
            ),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(
                Icons.warning_amber_rounded,
                color: PG.dangerText,
              ),
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SAFETY FIRST',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    color: PG.dangerText,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Do not use the phone while driving.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: PG.dangerText,
                  ),
                ),
              ],
            ),
          ),
        ],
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
          height: 64,
          decoration: BoxDecoration(
            color: PG.plum,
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
                      child: const ColoredBox(color: PG.magenta),
                    ),
                  ),
                ),
              ),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.flag_outlined,
                      size: 22,
                      color: PG.tint,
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
                                : 'Press and hold to end trip',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const Text(
                            'Hold for 2 seconds to finalize',
                            style: TextStyle(
                              fontSize: 11,
                              color: PG.tint,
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
