import 'dart:async';

import 'package:flutter/material.dart';

import '../screens/permission_explainer_screen.dart';
import '../state/app_state.dart';
import '../services/passenger_button_service.dart';
import '../services/real_ble_button_service.dart';
import '../theme.dart';
import 'common.dart';

/// Starts connecting the handlebar button: the Bluetooth explanation (once),
/// then the pairing bottom sheet.
Future<void> startDevicePairing(BuildContext context, AppState state) async {
  if (!state.bluetoothExplained) {
    final accepted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            const PermissionExplainerScreen(kind: PermissionKind.bluetooth),
      ),
    );
    if (accepted != true) return;
    state.bluetoothExplained = true;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _PairingSheet(state: state),
  );
}

enum _Step {
  searching,
  found,
  connecting,
  noDevice,
  bluetoothOff,
  permissionDenied,
  connectionFailed,
}

/// Scans for a real PassaGo BLE device, while preserving the simulated flow
/// when the demo service is explicitly selected.
class _PairingSheet extends StatefulWidget {
  const _PairingSheet({required this.state});

  final AppState state;

  @override
  State<_PairingSheet> createState() => _PairingSheetState();
}

class _PairingSheetState extends State<_PairingSheet> {
  _Step _step = _Step.searching;
  Timer? _searchTimer;
  StreamSubscription<DiscoveredButtonDevice>? _discoverySub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<String>? _diagnosticSub;
  String? _foundDeviceId;
  String? _foundDeviceName;
  String? _connectionError;
  String? _scanError;
  String _scanDiagnostic = 'Waiting for scan results...';
  bool get _isRealBle => widget.state.buttonService is RealBleButtonService;

  @override
  void initState() {
    super.initState();
    if (_isRealBle) {
      _discoverySub = widget.state.buttonService.discoveries.listen((device) {
        if (!mounted) return;
        setState(() {
          _foundDeviceId = device.id;
          _foundDeviceName = device.name;
          _step = _Step.found;
        });
      });
      _errorSub = widget.state.buttonService.scanErrors.listen((error) {
        if (!mounted) return;
        setState(() {
          _scanError = error;
          if (error.contains('turned off')) {
            _step = _Step.bluetoothOff;
          } else if (error.contains('permissions denied')) {
            _step = _Step.permissionDenied;
          } else if (error.contains('Connection failed')) {
            _step = _Step.connectionFailed;
            _connectionError = error;
          } else if (error.contains('Unable to check Bluetooth state')) {
            _step = _Step.connectionFailed;
            _connectionError = error;
          } else if (_foundDeviceId == null) {
            _step = _Step.noDevice;
          }
        });
      });
      _diagnosticSub =
          widget.state.buttonService.scanDiagnostics.listen((diagnostic) {
        if (!mounted) return;
        setState(() => _scanDiagnostic = diagnostic);
      });
      unawaited(widget.state.buttonService.startScan(
        timeout: const Duration(seconds: 15),
      ));
      _searchTimer = Timer(const Duration(seconds: 16), () {
        if (mounted && _step == _Step.searching) {
          if (_scanDiagnostic == 'Scanning for BLE advertisements...' ||
              _scanDiagnostic.startsWith('BLE devices seen: 0')) {
            _scanDiagnostic =
                'Scan finished with no BLE advertisements received.';
          }
          setState(() => _step = _Step.noDevice);
        }
      });
    } else {
      _searchTimer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) setState(() => _step = _Step.found);
      });
    }
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _discoverySub?.cancel();
    _errorSub?.cancel();
    _diagnosticSub?.cancel();
    unawaited(widget.state.buttonService.stopScan());
    super.dispose();
  }

  Future<void> _connect() async {
    setState(() => _step = _Step.connecting);
    try {
      if (_isRealBle) {
        await widget.state.buttonService.connectTo(_foundDeviceId ?? '');
      } else {
        await widget.state.connectButton();
      }
      if (mounted && widget.state.connection == ButtonConnection.connected) {
        Navigator.of(context).pop();
      } else if (mounted) {
        setState(() {
          _step = _Step.connectionFailed;
          _connectionError ??= 'The device did not complete GATT connection.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _step = _Step.connectionFailed;
          _connectionError = error.toString();
        });
      }
    }
  }

  Future<void> _retryScan() async {
    _searchTimer?.cancel();
    setState(() {
      _step = _Step.searching;
      _foundDeviceId = null;
      _foundDeviceName = null;
      _connectionError = null;
      _scanError = null;
      _scanDiagnostic = 'Waiting for scan results...';
    });
    _searchTimer = Timer(const Duration(seconds: 16), () {
      if (mounted && _step == _Step.searching) {
        if (_scanDiagnostic == 'Scanning for BLE advertisements...' ||
            _scanDiagnostic.startsWith('BLE devices seen: 0')) {
          _scanDiagnostic =
              'Scan finished with no BLE advertisements received.';
        }
        setState(() => _step = _Step.noDevice);
      }
    });
    await widget.state.buttonService.startScan(
      timeout: const Duration(seconds: 15),
    );
  }

  String get _foundDeviceLabel {
    final name = _foundDeviceName;
    return name == null || name.isEmpty ? 'PassaGo device' : name;
  }

  String get _connectionFailureText {
    final error = _connectionError;
    if (error == null || error.isEmpty) {
      return 'Keep the device close and retry pairing.';
    }
    return 'Keep the device close and retry. $error';
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    switch (_step) {
      case _Step.searching:
        content = Column(
          children: [
            _SearchRadar(),
            SizedBox(height: 8),
            Text(
              'Searching for nearby devices...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: context.pg.ink,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Keep your handlebar button turned on and close to your phone.',
              textAlign: TextAlign.center,
              style:
                  TextStyle(fontSize: 12, height: 1.4, color: context.pg.body),
            ),
          ],
        );
      case _Step.noDevice:
        content = _Status(
          title: 'No PassaGo device found',
          text:
              'Turn on the handlebar button and keep it close, then scan again. $_scanDiagnostic'
              '${_scanError == null ? '' : ' Scan error: $_scanError'}',
          busy: false,
        );
      case _Step.bluetoothOff:
        content = const _Status(
          title: 'Bluetooth is off',
          text: 'Turn on Bluetooth in your phone settings, then try again.',
          busy: false,
        );
      case _Step.permissionDenied:
        content = const _Status(
          title: 'Bluetooth permission denied',
          text: 'Allow nearby devices/Bluetooth access, then scan again.',
          busy: false,
        );
      case _Step.connectionFailed:
        content = _Status(
          title: 'Could not connect',
          text: _connectionFailureText,
          busy: false,
        );
      case _Step.found:
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Nearby devices',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: context.pg.ink,
              ),
            ),
            const SizedBox(height: 8),
            PgPanel(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: context.pg.tint,
                      borderRadius: BorderRadius.circular(PG.radius),
                    ),
                    child: Icon(
                      Icons.bluetooth,
                      color: context.pg.magenta,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _foundDeviceLabel,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: context.pg.ink,
                          ),
                        ),
                        Row(
                          children: [
                            StatusDot(color: context.pg.magenta, size: 6),
                            SizedBox(width: 5),
                            Text(
                              'Nearby • Ready to pair',
                              style: TextStyle(
                                  fontSize: 11, color: context.pg.body),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: context.pg.muted),
                ],
              ),
            ),
          ],
        );
      case _Step.connecting:
        content = const _Status(
          title: 'Connecting to your button...',
          text: 'Keep the device close. This may take a few seconds.',
          busy: true,
        );
    }

    return Container(
      decoration: BoxDecoration(
        color: context.pg.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        border: Border(top: BorderSide(color: context.pg.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.pg.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Connect handlebar button',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: context.pg.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            StatusDot(
                              color: context.pg.magenta,
                              size: 7,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _step == _Step.found
                                  ? 'Device found'
                                  : _step == _Step.connecting
                                      ? 'Connecting'
                                      : 'BLE scanner active',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: context.pg.magenta,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close pairing',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.topCenter,
                child: content,
              ),
              const SizedBox(height: 18),
              if (_step == _Step.found)
                PgButton(
                  label: 'Connect',
                  icon: Icons.bluetooth_connected,
                  onPressed: _connect,
                )
              else if (_step == _Step.noDevice ||
                  _step == _Step.bluetoothOff ||
                  _step == _Step.permissionDenied ||
                  _step == _Step.connectionFailed)
                PgButton(
                  label: 'Scan again',
                  icon: Icons.bluetooth_searching,
                  onPressed: _retryScan,
                )
              else if (_step != _Step.connecting)
                PgButton(
                  label: 'Cancel',
                  outlined: true,
                  height: 48,
                  onPressed: () => Navigator.of(context).pop(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchRadar extends StatelessWidget {
  const _SearchRadar();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 176,
      height: 176,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (final size in [176.0, 136.0, 96.0])
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: context.pg.tint.withOpacity(0.35),
                shape: BoxShape.circle,
                border: Border.all(
                  color: context.pg.magenta.withOpacity(0.35),
                ),
              ),
            ),
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: context.pg.plum,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.pg.magenta.withOpacity(0.5)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.bluetooth_searching,
                  color: Theme.of(context).colorScheme.onPrimary,
                  size: 30,
                ),
                SizedBox(height: 3),
                Text(
                  'PG-BTN',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    color: context.pg.tint,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 24,
            right: 32,
            child: StatusDot(color: context.pg.magenta, size: 12),
          ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.title, required this.text, required this.busy});

  final String title;
  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (busy)
          Padding(
            padding: EdgeInsets.only(top: 2, right: 14),
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: context.pg.magenta,
              ),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: context.pg.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                style: TextStyle(
                    fontSize: 13, height: 1.4, color: context.pg.body),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
