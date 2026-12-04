import 'package:flutter/material.dart';

import '../services/passenger_button_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/pairing_sheet.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final connection = state.connection;
    final deviceStatus = switch (connection) {
      ButtonConnection.connected => 'Connected',
      ButtonConnection.connecting => 'Connecting...',
      ButtonConnection.reconnecting => 'Connection lost - reconnecting',
      ButtonConnection.disconnected => 'Not connected',
    };

    return Scaffold(
      appBar: pgAppBar(
        context,
        title: 'Settings',
        showLogo: false,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 672),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const _SettingsSectionTitle('Appearance'),
                const SizedBox(height: 8),
                PgPanel(
                  padding: const EdgeInsets.all(12),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: context.pg.surface,
                      borderRadius: BorderRadius.circular(PG.radius),
                    ),
                    child: Row(
                      children: [
                        _ThemeOption(
                          label: 'Light',
                          icon: Icons.light_mode_outlined,
                          selected: state.themeMode == ThemeMode.light,
                          onTap: () =>
                              _setTheme(context, state, ThemeMode.light),
                        ),
                        _ThemeOption(
                          label: 'Dark',
                          icon: Icons.dark_mode_outlined,
                          selected: state.themeMode == ThemeMode.dark,
                          onTap: () =>
                              _setTheme(context, state, ThemeMode.dark),
                        ),
                        _ThemeOption(
                          label: 'System Default',
                          icon: Icons.contrast,
                          selected: state.themeMode == ThemeMode.system,
                          onTap: () =>
                              _setTheme(context, state, ThemeMode.system),
                        ),
                      ],
                    ),
                  ),
                ),
                if (state.themePreferenceError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    state.themePreferenceError!,
                    style:
                        TextStyle(fontSize: 13, color: context.pg.dangerText),
                  ),
                ],
                const SizedBox(height: 24),
                const _SettingsSectionTitle('Hardware'),
                const SizedBox(height: 8),
                PgPanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: context.pg.surface,
                              borderRadius:
                                  BorderRadius.circular(PG.radiusSmall),
                            ),
                            child: Icon(
                              Icons.bluetooth,
                              color: context.pg.body,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Bluetooth Clicker',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: context.pg.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  deviceStatus,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color:
                                        connection == ButtonConnection.connected
                                            ? context.pg.successText
                                            : context.pg.body,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (connection == ButtonConnection.disconnected)
                            PgTextButton(
                              label: 'Connect',
                              onPressed: () =>
                                  startDevicePairing(context, state),
                            ),
                        ],
                      ),
                      if (connection == ButtonConnection.connected)
                        Column(
                          children: [
                            Divider(height: 1, color: context.pg.border),
                            InkWell(
                              onTap: state.disconnectButton,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.link_off,
                                      color: context.pg.body,
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      'Forget device',
                                      style: TextStyle(
                                        fontSize: 15,
                                        color: context.pg.ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const _SettingsSectionTitle('Driver account'),
                const SizedBox(height: 8),
                PgPanel(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: context.pg.tint,
                                borderRadius:
                                    BorderRadius.circular(PG.radiusSmall),
                              ),
                              child: Icon(
                                Icons.person_outline,
                                color: context.pg.plum,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${state.driverName} • Body No. '
                                '${state.driverBodyNo}',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: context.pg.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: context.pg.border),
                      InkWell(
                        onTap: () {
                          state.signOut();
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: context.pg.dangerFill.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius:
                                      BorderRadius.circular(PG.radiusSmall),
                                ),
                                child: Icon(
                                  Icons.logout,
                                  color: context.pg.dangerText,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Log out',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: context.pg.dangerText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const _SettingsSectionTitle('About'),
                const SizedBox(height: 8),
                PgPanel(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: context.pg.magenta),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Operational notice: PassaGo is designed for '
                          'authorized tricycle drivers. Ensure your device '
                          'is securely mounted before starting a trip.',
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: context.pg.body,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                PgPanel(
                  padding: EdgeInsets.zero,
                  child: ExpansionTile(
                    title: Text(
                      'Accessibility and demo tools',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: context.pg.ink,
                      ),
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    children: [
                      const _SettingsSectionTitle('Text size'),
                      const SizedBox(height: 8),
                      PgSegmented(
                        labels: const ['Normal', 'Large'],
                        selected: state.largeText ? 1 : 0,
                        onChanged: (i) => state.setLargeText(i == 1),
                      ),
                      const SizedBox(height: 16),
                      const _SettingsSectionTitle('Demo tools'),
                      const SizedBox(height: 8),
                      PgButton(
                        label: 'Simulate next driver leaving the line',
                        outlined: true,
                        height: 48,
                        onPressed: state.shiftActive
                            ? state.simulateDriverCycle
                            : null,
                      ),
                      const SizedBox(height: 8),
                      PgButton(
                        label: 'Simulate Bluetooth connection lost',
                        outlined: true,
                        height: 48,
                        onPressed: connection == ButtonConnection.connected
                            ? state.simulateConnectionLoss
                            : null,
                      ),
                      const SizedBox(height: 8),
                      PgButton(
                        label: 'Reset demo data',
                        outlined: true,
                        height: 48,
                        onPressed: () => _confirmReset(context, state),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _setTheme(
    BuildContext context,
    AppState state,
    ThemeMode mode,
  ) async {
    try {
      await state.setThemeMode(mode);
    } catch (error) {
      if (context.mounted) showInfoSnack(context, error.toString());
    }
  }

  Future<void> _confirmReset(BuildContext context, AppState state) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Reset demo data?',
      message: 'This ends any shift, restores the sample drivers and trips, '
          'and returns to the start.',
      safeLabel: 'Cancel',
      confirmLabel: 'Reset demo data',
    );
    if (confirmed != true) return;
    state.resetDemo();
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  const _SettingsSectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        color: context.pg.body,
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(PG.radius),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 64),
          decoration: BoxDecoration(
            color: selected ? context.pg.canvas : Colors.transparent,
            border: Border.all(
              color: selected ? context.pg.magenta : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(PG.radius),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? context.pg.magenta : context.pg.body,
              ),
              const SizedBox(height: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? context.pg.ink : context.pg.body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
