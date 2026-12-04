import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import '../state/app_state.dart';
import 'login_screen.dart';
import 'shift_gate.dart';

/// Screen 1 of 6: Welcome.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _openLogin(BuildContext context) {
    // A driver who is still signed in from last time skips the login.
    if (AppScope.of(context).signedIn) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ShiftGate()),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 40,
                maxWidth: 448,
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Center(child: PgWordmark(height: 44)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          Text(
                            'Fair passenger turns for every driver.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 28,
                              height: 1.25,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: context.pg.ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'PassaGo gives priority to available drivers who '
                            'have served fewer passengers, so every tricycle '
                            'on the line gets a fair share of trips.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.5,
                              color: context.pg.body,
                            ),
                          ),
                          const SizedBox(height: 24),
                          PgPanel(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: const [
                                _Feature(
                                  icon: Icons.format_list_numbered,
                                  title: 'Fair queue',
                                  text: 'Drivers with fewer passengers served '
                                      'move to the front of the line.',
                                ),
                                _FeatureDivider(),
                                _Feature(
                                  icon: Icons.schedule,
                                  title: 'AM / PM shifts',
                                  text: 'Clear shift tracking keeps your '
                                      'morning and afternoon turns organized.',
                                ),
                                _FeatureDivider(),
                                _Feature(
                                  icon: Icons.receipt_long,
                                  title: 'Trip records',
                                  text: 'Review completed rides and passenger '
                                      'counts anytime in one place.',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        PgButton(
                          label: 'Get Started',
                          trailingIcon: Icons.arrow_forward,
                          height: 52,
                          onPressed: () => _openLogin(context),
                        ),
                        TextButton(
                          onPressed: () => _openLogin(context),
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: context.pg.plum,
                          ),
                          child: const Text(
                            'I already have an account — Log in',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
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

class _Feature extends StatelessWidget {
  const _Feature({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: context.pg.surfaceContainer,
            borderRadius: BorderRadius.circular(PG.radius),
          ),
          child: Icon(icon, size: 22, color: context.pg.magenta),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.pg.ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                text,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: context.pg.body,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FeatureDivider extends StatelessWidget {
  const _FeatureDivider();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Divider(height: 1, color: context.pg.borderSoft),
      );
}
