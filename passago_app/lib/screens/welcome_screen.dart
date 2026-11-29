import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

/// Screen 1 of 6: Welcome.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _openLogin(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Entrance(
                delayMs: 40,
                child: Column(
                  children: [
                    PgWordmark(height: 56),
                    SizedBox(height: 20),
                    Text(
                      'Drive with PassaGo',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: PG.ink,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Drivers with fewer passengers are prioritized.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: PG.body,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const Entrance(
                delayMs: 140,
                child: _Feature(
                  icon: Icons.balance,
                  title: 'Fair queue system',
                  text: 'Fair queue system for every driver.',
                ),
              ),
              const SizedBox(height: 12),
              const Entrance(
                delayMs: 210,
                child: _Feature(
                  icon: Icons.schedule,
                  title: 'Flexible shift hours',
                  text: 'Choose between flexible AM and PM driving shifts.',
                ),
              ),
              const SizedBox(height: 12),
              const Entrance(
                delayMs: 280,
                child: _Feature(
                  icon: Icons.verified_outlined,
                  title: 'Trip logs',
                  text: 'Your trips and passenger counts are recorded '
                      'automatically.',
                ),
              ),
              const SizedBox(height: 28),
              Entrance(
                delayMs: 350,
                child: Column(
                  children: [
                    PgButton(
                      label: 'Get started',
                      trailingIcon: Icons.arrow_forward,
                      onPressed: () => _openLogin(context),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () => _openLogin(context),
                      child: const Text.rich(
                        TextSpan(
                          text: 'Already have a Driver ID — ',
                          style: TextStyle(color: PG.body),
                          children: [
                            TextSpan(
                              text: 'Log in',
                              style: TextStyle(
                                color: PG.magenta,
                                fontWeight: FontWeight.w600,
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
              const Text(
                'PassaGo Driver Application',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: PG.muted),
              ),
            ],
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
    return PgPanel(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: PG.surfaceContainer,
              borderRadius: BorderRadius.circular(PG.radius),
            ),
            child: Icon(icon, size: 22, color: PG.magenta),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: PG.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: PG.body,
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
