import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';

enum PermissionKind { bluetooth, camera }

/// A plain explanation shown BEFORE the system permission request, so the
/// driver knows why the permission is needed. Pops with true on Continue and
/// false on Not now.
///
/// The real system request is added together with the camera and Bluetooth
/// code. For now Continue only records that the explanation was seen.
class PermissionExplainerScreen extends StatelessWidget {
  const PermissionExplainerScreen({super.key, required this.kind});

  final PermissionKind kind;

  bool get _isBluetooth => kind == PermissionKind.bluetooth;

  @override
  Widget build(BuildContext context) {
    final title =
        _isBluetooth ? 'Allow Bluetooth access' : 'Allow camera access';
    final text = _isBluetooth
        ? 'PassaGo uses Bluetooth to connect to your handlebar button so you '
            'can count passengers without touching your phone.'
        : 'PassaGo uses your camera to scan the terminal QR code when you '
            'join the queue.';

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(height: 8),
              Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: context.pg.plum,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _isBluetooth
                          ? Icons.bluetooth_searching
                          : Icons.qr_code_scanner,
                      size: 40,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: context.pg.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      color: context.pg.body,
                    ),
                  ),
                ],
              ),
              Column(
                children: [
                  PgButton(
                    label: 'Continue',
                    height: 52,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: 4),
                  PgTextButton(
                    label: 'Not now',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
