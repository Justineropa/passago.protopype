import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models.dart';
import '../services/passenger_button_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/pairing_sheet.dart';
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
    final mismatchMessage = state.pendingEventBelongsToAnotherDriver
        ? 'This saved press belongs to another demo driver’s shift. It was '
            'not counted here and cannot be reassigned to this account. '
            'Discard it or switch back to the original driver.'
        : !state.shiftActive
            ? 'A saved press is waiting, but there is no active shift. It remains '
                'on the device until you choose how to handle the stored presses.'
            : mismatchEvent?.shiftId == null
                ? 'A saved press has no shift owner, so it was not counted. '
                    'Choose whether to add the queued presses to this shift or '
                    'discard them.'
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
        if (state.dataPersistenceError != null) ...[
          const SizedBox(height: 8),
          PgPanel(
            padding: const EdgeInsets.all(12),
            child: Text(
              state.dataPersistenceError!,
              style: TextStyle(color: context.pg.dangerText),
            ),
          ),
        ],
        const SizedBox(height: 12),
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
                    Icon(
                      Icons.warning_amber_rounded,
                      color: context.pg.dangerText,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        mismatchMessage,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: context.pg.body,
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
                      if (mismatchEvent?.isTripEnd != true &&
                          !state.pendingEventBelongsToAnotherDriver)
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
        _QueueCard(state: state),
        const SizedBox(height: 12),
        _PassengerCard(state: state),
        const SizedBox(height: 16),
        PgButton(
          icon: Icons.logout,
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
      color: context.pg.tint,
      borderColor: context.pg.borderSoft,
      padding: const EdgeInsets.all(12),
      child: Text(
        'Passengers: ${state.shiftPassengers} of ${state.quota}\n'
        'Trips: ${state.shiftTripCount}',
        style: TextStyle(fontSize: 14, height: 1.5, color: context.pg.body),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${state.driverName}  •  Body No. ${state.driverBodyNo}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: context.pg.ink,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.location_on_outlined,
                  size: 18, color: context.pg.body),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  MockData.terminalName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: context.pg.body),
                ),
              ),
              PgTag(
                '${state.shift?.label ?? ''} shift',
                background: context.pg.surfaceContainer,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _AvailabilityPill(
                  label: 'Available',
                  selected: state.phase != DriverPhase.onBreak,
                  onTap: state.phase == DriverPhase.onBreak
                      ? () => state.setBreak(false)
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AvailabilityPill(
                  label: 'On Trip',
                  selected: false,
                  onTap: null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AvailabilityPill(
                  label: 'Break',
                  selected: state.phase == DriverPhase.onBreak,
                  onTap: () => state.setBreak(
                    state.phase != DriverPhase.onBreak,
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

class _AvailabilityPill extends StatelessWidget {
  const _AvailabilityPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.pg.magenta : context.pg.body;
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: selected
              ? Theme.of(context).colorScheme.onSecondary
              : context.pg.body,
          backgroundColor: selected ? context.pg.magenta : Colors.transparent,
          side: BorderSide(
            color: selected ? context.pg.magenta : context.pg.border,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PG.radius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              StatusDot(
                  color: Theme.of(context).colorScheme.onSecondary, size: 7),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                      ? Theme.of(context).colorScheme.onSecondary
                      : color,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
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
    var subtitleColor = context.pg.muted;
    switch (connection) {
      case ButtonConnection.connected:
        title = 'Clicker: Connected';
        if (state.lowBattery) {
          subtitle = 'Low battery - charge or replace soon';
          subtitleColor = context.pg.dangerText;
        } else {
          subtitle = 'Battery: ${state.batteryPercent ?? '--'}%';
        }
      case ButtonConnection.connecting:
        title = 'Clicker: Connecting';
        subtitle = 'Keep the device close to your phone.';
      case ButtonConnection.reconnecting:
        title = 'Clicker: Connection lost';
        subtitle = 'Reconnecting... App passenger counts remain saved.';
      case ButtonConnection.disconnected:
        title = 'Clicker: Not paired';
        subtitle = 'Pair the handlebar button to count hands-free.';
    }

    final busy = connection == ButtonConnection.connecting ||
        connection == ButtonConnection.reconnecting;

    return PgPanel(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: context.pg.surfaceContainer,
              borderRadius: BorderRadius.circular(PG.radiusSmall),
            ),
            child: Icon(
              connection == ButtonConnection.connected
                  ? Icons.bluetooth_connected
                  : Icons.bluetooth_disabled,
              size: 22,
              color: connection == ButtonConnection.connected
                  ? context.pg.magenta
                  : context.pg.muted,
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
                          ? context.pg.magenta
                          : context.pg.muted,
                      size: 7,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: context.pg.ink,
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
            Padding(
              padding: EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: context.pg.magenta,
                ),
              ),
            )
          else if (connection == ButtonConnection.disconnected)
            PgTextButton(
              label: 'Pair',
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
    return PgPanel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  "Today's summary",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.pg.body,
                  ),
                ),
              ),
              Text(
                '${state.shift?.label ?? ''} shift',
                style: TextStyle(fontSize: 12, color: context.pg.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Trips',
                  value: '${state.shiftTripCount}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricTile(
                  label: 'Passengers',
                  value: '${state.shiftPassengers}',
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: _MetricTile(label: 'Fares', value: '--'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => state.registerPassenger(fromButton: false),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add passenger manually'),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.pg.plum,
                side: BorderSide(color: context.pg.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(PG.radius),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.pg.surface,
        borderRadius: BorderRadius.circular(PG.radiusSmall),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: context.pg.body),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: context.pg.ink,
            ),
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
    final isInQueue = state.phase == DriverPhase.inQueue;
    final isOnBreak = state.phase == DriverPhase.onBreak;
    final position = state.myPosition;
    final next = state.nextInLine;

    return PgPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isOnBreak ? 'Availability paused' : 'Priority Position',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: context.pg.body,
                  ),
                ),
              ),
              PgTag(
                'Passengers served: ${state.shiftPassengers}',
                background: context.pg.surfaceContainer,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                isInQueue && position != null ? '#$position' : '#--',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: context.pg.ink,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  isInQueue
                      ? 'of ${state.line.length} in line'
                      : 'of ${state.line.length} available',
                  style: TextStyle(fontSize: 14, color: context.pg.body),
                ),
              ),
            ],
          ),
          if (isInQueue && next != null) ...[
            const SizedBox(height: 4),
            Text(
              next.isMe
                  ? 'You are next for dispatch'
                  : 'Next: ${next.name} • Body ${next.bodyNo}',
              style: TextStyle(
                fontSize: 13,
                color: next.isMe ? context.pg.magenta : context.pg.body,
                fontWeight: next.isMe ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ] else if (isOnBreak) ...[
            const SizedBox(height: 4),
            Text(
              'You are not receiving dispatches while on break.',
              style: TextStyle(fontSize: 13, color: context.pg.body),
            ),
          ],
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => AppScope.of(context).setTab(1),
            icon: const Icon(Icons.groups_outlined),
            label: const Text('View passenger queue'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: context.pg.body,
              side: BorderSide(color: context.pg.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(PG.radius),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (isInQueue)
            PgButton(
              label: 'Leave Queue',
              outlined: true,
              onPressed: () => _confirmLeaveQueue(context, state),
            )
          else if (isOnBreak)
            PgButton(
              label: 'Resume Availability',
              icon: Icons.play_arrow,
              onPressed: () => state.setBreak(false),
            )
          else
            PgButton(
              label: 'Join Queue / Scan Terminal QR',
              icon: Icons.qr_code_scanner,
              onPressed: () => openQrScan(context, state),
            ),
        ],
      ),
    );
  }
}
