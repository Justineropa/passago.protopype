import 'package:flutter/material.dart';

import '../data/mock_data.dart';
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
      showInfoSnack(context, 'You cannot join the queue right now.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scanSize =
        (MediaQuery.sizeOf(context).width - 32).clamp(0.0, 340.0).toDouble();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: PG.page,
        surfaceTintColor: Colors.transparent,
        foregroundColor: PG.ink,
        leading: IconButton(
          tooltip: 'Close scanner and return to dashboard',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Column(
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
                StatusDot(color: PG.pink, size: 7),
                SizedBox(width: 6),
                Text(
                  'Ready to scan',
                  style: TextStyle(fontSize: 11, color: PG.body),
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
              color: PG.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.qr_code_scanner,
              size: 22,
              color: PG.body,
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
                    color: PG.plum,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        margin: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: PG.scanBackdrop,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      CustomPaint(
                        size: Size(scanSize - 44, scanSize - 44),
                        painter: const _ScanFramePainter(),
                      ),
                      const Icon(
                        Icons.filter_center_focus,
                        size: 30,
                        color: Colors.white70,
                      ),
                      Positioned(
                        left: 44,
                        right: 44,
                        child: Container(
                          height: 2,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                PG.pink,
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
            const Column(
              children: [
                PgTag(
                  'Terminal Dispatch Booth',
                  background: PG.surfaceContainerHigh,
                  color: PG.magenta,
                ),
                SizedBox(height: 8),
                Text(
                  'Scan the terminal QR code to join the queue',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: PG.ink,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Align the QR code at the terminal within the frame.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: PG.body,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            PgPanel(
              color: PG.surfaceContainer,
              borderColor: PG.surfaceContainer,
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: PG.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.storefront_outlined,
                      color: PG.plum,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      MockData.terminalName,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: PG.ink,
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
            const Text(
              'Demo mode: camera scanning is simulated.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: PG.muted),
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
  const _ScanFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PG.magenta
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      PgTag(
                        'Live Queue',
                        background: PG.surfaceContainer,
                        color: PG.magenta,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: PG.plum,
                          borderRadius: BorderRadius.circular(PG.radius),
                        ),
                        child: const Icon(
                          Icons.check,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'You joined the queue.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: PG.plum,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Terminal check-in verified. Stay near the dispatch '
                        'area while you wait.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: PG.body,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  PgPanel(
                    color: PG.surface,
                    borderColor: PG.surface,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'QUEUE STATUS',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 0.4,
                                fontWeight: FontWeight.w500,
                                color: PG.body,
                              ),
                            ),
                            const Text(
                              'Auto-synced',
                              style: TextStyle(
                                fontSize: 11,
                                color: PG.magenta,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Your position in line',
                          style: TextStyle(fontSize: 12, color: PG.body),
                        ),
                        Text(
                          position == null ? '-' : '#$position',
                          style: const TextStyle(
                            fontSize: 64,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                            color: PG.plum,
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: PG.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(PG.radiusSmall),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.near_me_outlined,
                                size: 18,
                                color: PG.plum,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  MockData.terminalName,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: PG.plum,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'The line stays in arrival order. Only who goes '
                          'next changes.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: PG.body,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _QueueStat(
                                label: 'Drivers ahead',
                                value: '${position == null ? 0 : position - 1}',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _QueueStat(
                                label: 'Units in line',
                                value: '${state.line.length}',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const PgPanel(
                    color: PG.surfaceContainerHigh,
                    borderColor: PG.surfaceContainerHigh,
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
                            'Count your first passenger with +1 or the '
                            'handlebar button to start your trip.',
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
                label: 'Back to dashboard',
                icon: Icons.arrow_back,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueStat extends StatelessWidget {
  const _QueueStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return PgPanel(
      color: PG.surfaceContainer,
      borderColor: PG.surfaceContainer,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: PG.body)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: PG.plum,
            ),
          ),
        ],
      ),
    );
  }
}
