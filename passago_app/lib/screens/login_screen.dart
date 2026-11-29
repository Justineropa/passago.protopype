import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'shift_gate.dart';

/// Screen 2 of 6: Driver Login.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _idController = TextEditingController();
  final _pinController = TextEditingController();
  bool _showPin = false;
  bool _remember = true;
  bool _showForgotNotice = false;

  @override
  void initState() {
    super.initState();
    _idController.addListener(_refresh);
    _pinController.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _idController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  // Prototype rule: any ID of 3 or more characters and any 6-digit PIN works.
  // Real authentication replaces this later.
  bool get _canLogIn =>
      _idController.text.trim().length >= 3 && _pinController.text.length == 6;

  void _logIn() {
    AppScope.of(context).signIn();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const ShiftGate()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: pgAppBar(
        title: 'Driver login',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Entrance(
                delayMs: 40,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PgWordmark(height: 36),
                    SizedBox(height: 20),
                    Text(
                      'Driver Login',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: PG.ink,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Sign in with your Driver ID and 6-digit PIN',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: PG.body,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Entrance(
                delayMs: 140,
                child: _label('Driver ID'),
              ),
              const SizedBox(height: 6),
              Entrance(
                delayMs: 160,
                child: TextField(
                  controller: _idController,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(
                    hint: 'Driver ID',
                    suffix: const Icon(Icons.badge_outlined, color: PG.body),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Entrance(
                delayMs: 210,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _label('6-digit PIN'),
                    const Text(
                      'Numeric security code',
                      style: TextStyle(fontSize: 11, color: PG.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Entrance(
                delayMs: 230,
                child: TextField(
                  controller: _pinController,
                  obscureText: !_showPin,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: _decoration(
                    hint: '••••••',
                    suffix: TextButton(
                      onPressed: () => setState(() => _showPin = !_showPin),
                      style: TextButton.styleFrom(
                        foregroundColor: PG.body,
                        minimumSize: const Size(48, 48),
                      ),
                      child: Icon(
                        _showPin
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Entrance(
                delayMs: 280,
                child: Row(
                  children: [
                    Checkbox(
                      value: _remember,
                      onChanged: (v) => setState(() => _remember = v ?? false),
                    ),
                    const Expanded(
                      child: Text(
                        'Remember this device',
                        style: TextStyle(fontSize: 13, color: PG.ink),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(
                        () => _showForgotNotice = !_showForgotNotice,
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: PG.magenta,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                      child: const Text(
                        'Forgot PIN?',
                        style: TextStyle(
                          fontSize: 13,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_showForgotNotice) ...[
                const SizedBox(height: 8),
                PgPanel(
                  color: PG.surfaceContainerHigh,
                  borderColor: PG.surfaceContainerHigh,
                  padding: const EdgeInsets.all(14),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: PG.magenta, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Please visit your TODA Terminal Lead with your '
                          'driver accreditation badge to reset your 6-digit '
                          'terminal PIN.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: PG.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Entrance(
                delayMs: 330,
                child: Column(
                  children: [
                    PgButton(
                      label: 'Log in',
                      trailingIcon: Icons.arrow_forward,
                      onPressed: _canLogIn ? _logIn : null,
                    ),
                    const SizedBox(height: 8),
                    PgButton(
                      label: 'Cancel and return',
                      height: 48,
                      outlined: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: Opacity(
                  opacity: 0.4,
                  child: PgLogo(height: 28),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: PG.ink,
        ),
      );

  InputDecoration _decoration({required String hint, Widget? suffix}) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(PG.radius),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: PG.muted),
      filled: true,
      fillColor: PG.canvas,
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      constraints: const BoxConstraints(minHeight: 56),
      enabledBorder: border(PG.border),
      focusedBorder: border(PG.plum),
    );
  }
}
