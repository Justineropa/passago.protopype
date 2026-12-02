import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models.dart';
import '../services/passenger_button_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/pairing_sheet.dart';
import '../widgets/raise_quota_sheet.dart';
import 'qr_scan_screen.dart';

/// Screen 4 of 6: Driver Dashboard.
///
/// Shown while the driver is NOT on a trip. On a trip the app switches to
/// Trip mode instead (see shift_gate.dart).
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final mismatchEvent = state.pendingMismatchEvent;
    final mismatchMessage = !state.shiftActive
        ? 'A saved press is waiting, but there is no active shift. It remains '
            'on the device until you choose how to handle the stored presses.'
        : mismatchEvent?.isTripEnd == true
            ? 'A trip-end request from shift '
                '${mismatchEvent?.shiftId ?? 'unknown'} does not match active '
                'shift ${state.activeShiftId}. It will not end this trip. '
                'Discard the saved request to clear it.'
            : 'The next saved press is from shift '
                '${mismatchEvent?.shiftId ?? 'unknown'}, not active shift '
                '${state.activeShiftId}. It was not counted in this shift. '
                'Choose one action for every press currently queued on the device.';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Header(state: state),
        const SizedBox(height: 16),
        _DeviceCard(state: state),
        if (state.pendingShiftMismatch) ...[
          const SizedBox(height: 8),
          PgPanel(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: PG.dangerText,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        mismatchMessage,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: PG.body,
                        ),
                      ),
                    ),
                  ],
                ),
                if (state.pendingMismatchResolutionInProgress)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text('Updating saved presses...'),
                      ],
                    ),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (mismatchEvent?.isTripEnd != true)
                        PgTextButton(
                          label: 'Add all saved presses to this shift',
                          onPressed: state.shiftActive &&
                                  state.connection == ButtonConnection.connected
                              ? () => _confirmReassignMismatch(context, state)
                              : null,
                        ),
                      PgTextButton(
                        label: mismatchEvent?.isTripEnd == true
                            ? 'Discard saved trip-end request'
                            : 'Discard all saved presses',
                        onPressed:
                            state.connection == ButtonConnection.connected
                                ? () => _confirmDiscardMismatch(context, state)
                                : null,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        _PassengerCard(state: state),
        const SizedBox(height: 12),
        _QueueCard(state: state),
        const SizedBox(height: 20),
        PgButton(
          label: 'End shift',
          outlined: true,
          onPressed: () => _confirmEndShift(context, state),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

Future<void> _confirmReassignMismatch(
    BuildContext context, AppState state) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'Add all saved presses to this shift?',
    message: 'Every press currently stored on the device will be reassigned '
        'to this active shift and processed as it is replayed. Presses already '
        'recorded by the app will not be counted twice. You only confirm once.',
    safeLabel: 'Keep presses',
    confirmLabel: 'Add all presses',
  );
  if (confirmed != true) return;

  try {
    await state.reassignPendingMismatchToCurrentShift();
  } catch (error) {
    if (context.mounted) {
      showInfoSnack(context, 'Could not add saved presses: $error');
    }
  }
}

Future<void> _confirmDiscardMismatch(
    BuildContext context, AppState state) async {
  final tripEndRequest = state.pendingMismatchEvent?.isTripEnd == true;
  final confirmed = await showConfirmDialog(
    context,
    title: tripEndRequest
        ? 'Discard saved trip-end request?'
        : 'Discard all saved presses?',
    message: tripEndRequest
        ? 'This removes the saved trip-end request and all presses currently '
            'queued on the device.'
        : 'This permanently removes every press currently stored on the '
            'device. It will not add any presses to this shift.',
    safeLabel: tripEndRequest ? 'Keep request' : 'Keep presses',
    confirmLabel: tripEndRequest ? 'Discard request' : 'Discard all',
  );
  if (confirmed != true) return;

  try {
    await state.discardAllPendingMismatch();
    if (context.mounted) {
      showInfoSnack(
        context,
        tripEndRequest
            ? 'Pending trip-end request and presses discarded.'
            : 'All saved presses discarded.',
      );
    }
  } catch (error) {
    if (context.mounted) {
      showInfoSnack(context, 'Could not discard saved presses: $error');
    }
  }
}

Future<void> _confirmEndShift(BuildContext context, AppState state) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'End your shift?',
    message: 'Your passenger count and trips will be saved.',
    detail: PgPanel(
      color: PG.tint,
      borderColor: PG.borderSoft,
      padding: const EdgeInsets.all(12),
      child: Text(
        'Passengers: ${state.shiftPassengers} of ${state.quota}\n'
        'Trips: ${state.shiftTripCount}',
        style: const TextStyle(fontSize: 14, height: 1.5, color: PG.body),
      ),
    ),
    safeLabel: 'Keep driving',
    confirmLabel: 'End shift',
  );
  if (confirmed == true) state.endShiftManually();
}

Future<void> _confirmLeaveQueue(BuildContext context, AppState state) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'Leave the queue?',
    message: 'You will go to the end of the line if you join again.',
    safeLabel: 'Stay in line',
    confirmLabel: 'Leave queue',
  );
  if (confirmed == true) state.leaveQueue();
}

// ------------------------------------------------------------------ header

class _Header extends StatelessWidget {
  const _Header({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return PgPanel(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    StatusDot(color: PG.magenta),
                    SizedBox(width: 6),
                    Text(
                      'ACTIVE SHIFT',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: PG.magenta,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  state.driverName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: PG.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Body No. ${state.driverBodyNo} • '
                  '${state.shift?.label ?? ''} shift',
                  style: const TextStyle(fontSize: 12, color: PG.body),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            children: [
              const Text(
                'Break',
                style: TextStyle(fontSize: 11, color: PG.body),
              ),
              Switch(
                value: state.phase == DriverPhase.onBreak,
                onChanged: state.setBreak,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ device

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final connection = state.connection;

    final String title;
    final String subtitle;
    var subtitleColor = PG.muted;
    switch (connection) {
      case ButtonConnection.connected:
        title = 'Handlebar button connected';
        if (state.lowBattery) {
          subtitle = 'Low battery (${state.batteryPercent}%). Charge soon.';
          subtitleColor = PG.dangerText;
        } else {
          subtitle = state.batteryPercent == null
              ? 'Ready'
              : 'Battery ${state.batteryPercent}%';
        }
      case ButtonConnection.connecting:
        title = 'Connecting to handlebar button...';
        subtitle = 'Keep the device near your phone.';
      case ButtonConnection.reconnecting:
        title = 'Connection lost - reconnecting';
        subtitle = 'Passengers you count in the app are still saved.';
      case ButtonConnection.disconnected:
        title = 'Not connected - +1 button still works';
        subtitle = 'Tap Connect to pair Bluetooth clicker.';
    }

    final busy = connection == ButtonConnection.connecting ||
        connection == ButtonConnection.reconnecting;

    return PgPanel(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: PG.surfaceContainer,
              borderRadius: BorderRadius.circular(PG.radiusSmall),
            ),
            child: Icon(
              connection == ButtonConnection.connected
                  ? Icons.bluetooth_connected
                  : Icons.bluetooth_disabled,
              size: 18,
              color: connection == ButtonConnection.connected
                  ? PG.magenta
                  : PG.muted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusDot(
                      color: connection == ButtonConnection.connected
                          ? PG.magenta
                          : PG.muted,
                      size: 7,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: PG.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: subtitleColor),
                ),
              ],
            ),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: PG.magenta,
                ),
              ),
            )
          else if (connection == ButtonConnection.disconnected)
            PgTextButton(
              label: 'Connect',
              onPressed: () => startDevicePairing(context, state),
            ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- passengers

class _PassengerCard extends StatelessWidget {
  const _PassengerCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final progress = state.quota == 0
        ? 0.0
        : (state.shiftPassengers / state.quota).clamp(0.0, 1.0).toDouble();

    return PgPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Boarded Passengers',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: PG.body,
                ),
              ),
              PgTag('Not on a trip', background: PG.surfaceContainer),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: Tween<double>(begin: 0.85, end: 1).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: Text(
                  '${state.shiftPassengers}',
                  key: ValueKey<int>(state.shiftPassengers),
                  style: const TextStyle(
                    fontSize: 56,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: PG.ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'pax',
                style: TextStyle(fontSize: 18, color: PG.body),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Current quota',
                style: TextStyle(fontSize: 12, color: PG.body),
              ),
              PgTextButton(
                label: 'Raise quota',
                onPressed: () => showRaiseQuotaSheet(context, state),
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(PG.radiusSmall),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: PG.surfaceContainer,
              color: PG.pink,
            ),
          ),
          const SizedBox(height: 5),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${state.shiftPassengers} of ${state.quota} passengers',
              style: const TextStyle(fontSize: 11, color: PG.body),
            ),
          ),
          const SizedBox(height: 14),
          PgButton(
            label: '+1 passenger',
            icon: Icons.person_add_alt_1,
            height: 56,
            onPressed: () => state.registerPassenger(fromButton: false),
          ),
          const SizedBox(height: 8),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.touch_app_outlined, size: 14, color: PG.body),
              SizedBox(width: 4),
              Flexible(
                child: Text(
                  'Works with or without handlebar Bluetooth clicker',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: PG.body),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- queue

class _QueueCard extends StatelessWidget {
  const _QueueCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    final isInQueue = state.phase == DriverPhase.inQueue;
    final isOnBreak = state.phase == DriverPhase.onBreak;
    final title = isInQueue
        ? 'Waiting in queue'
        : isOnBreak
            ? 'On break'
            : 'Terminal Standby';

    switch (state.phase) {
      case DriverPhase.inQueue:
        final position = state.myPosition ?? 1;
        final next = state.nextInLine;
        final iAmNext = next != null && next.isMe;
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '#$position',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    color: PG.ink,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'of ${state.line.length} drivers in the dispatch line',
                    style: const TextStyle(fontSize: 14, color: PG.body),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (iAmNext)
              const PgTag(
                'You are next',
                background: PG.magentaTint,
                color: PG.magenta,
              )
            else
              Text(
                next == null ? '' : 'Next: ${next.name} (Body ${next.bodyNo})',
                style: const TextStyle(fontSize: 13, color: PG.muted),
              ),
            const SizedBox(height: 14),
            PgButton(
              label: 'Leave queue',
              outlined: true,
              onPressed: () => _confirmLeaveQueue(context, state),
            ),
          ],
        );
      case DriverPhase.onBreak:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'You left the queue. Join again after your break.',
              style: TextStyle(fontSize: 14, height: 1.4, color: PG.body),
            ),
            const SizedBox(height: 14),
            PgButton(
              label: 'Join queue',
              icon: Icons.qr_code_scanner,
              onPressed: () => openQrScan(context, state),
            ),
          ],
        );
      case DriverPhase.idle:
      case DriverPhase.onTrip:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'You are not in the queue. Scan the terminal QR code to join '
              'the end of the line.',
              style: TextStyle(fontSize: 14, height: 1.4, color: PG.body),
            ),
            const SizedBox(height: 14),
            PgButton(
              label: 'Join queue',
              icon: Icons.qr_code_scanner,
              onPressed: () => openQrScan(context, state),
            ),
          ],
        );
    }

    return PgPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: PG.surfaceContainer,
                  borderRadius: BorderRadius.circular(PG.radius),
                ),
                child: Icon(
                  isInQueue ? Icons.format_list_numbered : Icons.wrong_location,
                  color: PG.body,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: PG.ink,
                      ),
                    ),
                    Text(
                      isOnBreak
                          ? 'On break at ${MockData.terminalName}'
                          : isInQueue
                              ? MockData.terminalName
                              : 'Not currently in queue at '
                                  '${MockData.terminalName}',
                      style: const TextStyle(fontSize: 12, color: PG.body),
                    ),
                  ],
                ),
              ),
              if (isInQueue)
                PgTag(
                  '${state.line.length} in line',
                  background: PG.surfaceContainer,
                  color: PG.body,
                ),
            ],
          ),
          const SizedBox(height: 14),
          body,
        ],
      ),
    );
  }
}
