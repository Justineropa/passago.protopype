import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'permission_explainer_screen.dart';

/// Opens the QR check-in: the camera explanation (once), then the scan screen.
Future<void> openQrScan(BuildContext context, AppState state) async {
  if (!state.cameraExplained) {
    final accepted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            const PermissionExplainerScreen(kind: PermissionKind.camera),
      ),
    );
    if (accepted != true) return;
    state.cameraExplained = true;
  }
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(builder: (_) => const QrScanScreen()),
  );
}

/// Proof of arrival: the driver scans the QR code posted at the terminal to
/// join the queue.
///
/// PROTOTYPE: the camera and the real QR check are added in the next phase.
/// For now "Simulate scan success" stands in for scanning the demo QR code.
class QrScanScreen extends StatelessWidget {
  const QrScanScreen({super.key});

  void _simulateScan(BuildContext context) {
    final state = AppScope.of(context);
    if (state.joinQueue()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const QrSuccessScreen()),
      );
    } else {
      final message = !state.shiftActive
          ? 'Start a shift before checking in to the queue.'
          : 'You can only check in when you are off trip and not already '
              'waiting in the queue.';
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => QrFailureScreen(message: message),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scanSize =
        (MediaQuery.sizeOf(context).width - 32).clamp(0.0, 340.0).toDouble();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.pg.page,
        surfaceTintColor: Colors.transparent,
        foregroundColor: context.pg.ink,
        leading: IconButton(
          tooltip: 'Close scanner and return to dashboard',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Terminal Check-In',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            SizedBox(height: 2),
            Row(
              children: [
                StatusDot(color: context.pg.pink, size: 7),
                SizedBox(width: 6),
                Text(
                  'Ready to scan',
                  style: TextStyle(fontSize: 11, color: context.pg.body),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: context.pg.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.qr_code_scanner,
              size: 22,
              color: context.pg.body,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: SizedBox(
                width: scanSize,
                height: scanSize,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.pg.plum,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        margin: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: context.pg.scanBackdrop,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      CustomPaint(
                        size: Size(scanSize - 44, scanSize - 44),
                        painter: _ScanFramePainter(context.pg.magenta),
                      ),
                      Icon(
                        Icons.filter_center_focus,
                        size: 30,
                        color: Theme.of(context)
                            .colorScheme
                            .onPrimary
                            .withValues(alpha: 0.7),
                      ),
                      Positioned(
                        left: 44,
                        right: 44,
                        child: Container(
                          height: 2,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                context.pg.pink,
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Column(
              children: [
                PgTag(
                  'Terminal Dispatch Booth',
                  background: context.pg.surfaceContainerHigh,
                  color: context.pg.magenta,
                ),
                SizedBox(height: 8),
                Text(
                  'Scan the terminal QR code to join the queue',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: context.pg.ink,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Align the QR code at the terminal within the frame.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: context.pg.body,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            PgPanel(
              color: context.pg.surfaceContainer,
              borderColor: context.pg.surfaceContainer,
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: context.pg.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.storefront_outlined,
                      color: context.pg.plum,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      MockData.terminalName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: context.pg.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const PgButton(
              label: 'Camera unavailable in demo',
              icon: Icons.flashlight_on_outlined,
              outlined: true,
              height: 48,
              onPressed: null,
            ),
            const SizedBox(height: 8),
            Text(
              'Demo mode: camera scanning is simulated.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: context.pg.muted),
            ),
            const SizedBox(height: 12),
            PgButton(
              label: 'Simulate Scan Success',
              icon: Icons.check_circle_outline,
              onPressed: () => _simulateScan(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Four corner brackets around the scan area.
class _ScanFramePainter extends CustomPainter {
  const _ScanFramePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.square;
    const arm = 40.0;
    final w = size.width;
    final h = size.height;

    void corner(Offset a, Offset b, Offset c) {
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..lineTo(c.dx, c.dy),
        paint,
      );
    }

    corner(const Offset(0, arm), const Offset(0, 0), const Offset(arm, 0));
    corner(Offset(w - arm, 0), Offset(w, 0), Offset(w, arm));
    corner(Offset(0, h - arm), Offset(0, h), Offset(arm, h));
    corner(Offset(w - arm, h), Offset(w, h), Offset(w, h - arm));
  }

  @override
  bool shouldRepaint(covariant _ScanFramePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Shown right after a successful scan.
class QrSuccessScreen extends StatelessWidget {
  const QrSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final position = state.myPosition;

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
                    shrinkWrap: true,
                    children: [
                      Center(
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            color: context.pg.plum,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.pg.magenta,
                              width: 4,
                            ),
                          ),
                          child: Icon(
                            Icons.check,
                            size: 48,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Checked in to ${MockData.terminalName}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: context.pg.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You are now in the priority queue.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          color: context.pg.body,
                        ),
                      ),
                      const SizedBox(height: 24),
                      PgPanel(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _QueueDetail(
                              label: 'Queue position',
                              value: position == null ? '--' : '#$position',
                            ),
                            Divider(height: 20, color: context.pg.border),
                            _QueueDetail(
                              label: 'Shift',
                              value: state.shift?.label ?? '--',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: PgButton(
                  label: 'Go to Dashboard',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueDetail extends StatelessWidget {
  const _QueueDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 14, color: context.pg.body)),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: context.pg.ink,
          ),
        ),
      ],
    );
  }
}

class QrFailureScreen extends StatelessWidget {
  const QrFailureScreen({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: PgPanel(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: context.pg.dangerFill,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.error_outline,
                        size: 40,
                        color: context.pg.dangerText,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Unable to join queue',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: context.pg.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.4,
                        color: context.pg.body,
                      ),
                    ),
                    const SizedBox(height: 24),
                    PgButton(
                      label: 'Try Again',
                      icon: Icons.qr_code_scanner,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(height: 8),
                    PgButton(
                      label: 'Back to Dashboard',
                      outlined: true,
                      height: 48,
                      onPressed: () => Navigator.of(context)
                          .popUntil((route) => route.isFirst),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
