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
        context,
        title: '',
        showLogo: false,
        onBack: () => Navigator.of(context).pop(),
        actions: [
          IconButton(
            tooltip: 'Toggle light and dark mode',
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: () {
              final mode = Theme.of(context).brightness == Brightness.dark
                  ? ThemeMode.light
                  : ThemeMode.dark;
              AppScope.of(context)
                  .setThemeMode(mode)
                  .catchError((Object error) {
                if (context.mounted) {
                  showInfoSnack(context, 'Could not save appearance setting.');
                }
              });
            },
          ),
          IconButton(
            tooltip: 'Login help',
            icon: const Icon(Icons.help_outline),
            onPressed: () => showInfoSnack(
              context,
              'Use the Driver ID and 6-digit PIN issued by your TODA office.',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 40,
                maxWidth: 448,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: PgWordmark(height: 44),
                    ),
                  ),
                  Text(
                    'Driver Login',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: context.pg.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sign in with the Driver ID issued by your TODA office.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: context.pg.body,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _label('Driver ID'),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _idController,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration(
                      hint: 'TD-00000',
                      prefix:
                          Icon(Icons.badge_outlined, color: context.pg.body),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _label('6-digit PIN'),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _pinController,
                    obscureText: !_showPin,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: _decoration(
                      hint: '••••••',
                      prefix: Icon(Icons.lock_outline, color: context.pg.body),
                      suffix: IconButton(
                        tooltip: _showPin ? 'Hide PIN' : 'Show PIN',
                        onPressed: () => setState(() => _showPin = !_showPin),
                        icon: Icon(
                          _showPin
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Checkbox(
                        value: _remember,
                        onChanged: (value) =>
                            setState(() => _remember = value ?? false),
                      ),
                      Expanded(
                        child: Text(
                          'Remember this device',
                          style: TextStyle(
                            fontSize: 14,
                            color: context.pg.ink,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => _showForgotNotice = !_showForgotNotice,
                        ),
                        child: const Text('Forgot PIN?'),
                      ),
                    ],
                  ),
                  if (_showForgotNotice) ...[
                    const SizedBox(height: 8),
                    PgPanel(
                      color: context.pg.surface,
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        'Please visit your TODA office with your driver '
                        'accreditation badge to reset your 6-digit PIN.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: context.pg.body,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  PgButton(
                    label: 'Log in',
                    onPressed: _canLogIn ? _logIn : null,
                    height: 52,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => showInfoSnack(
                      context,
                      'Mobile OTP sign-in is not available in this prototype.',
                    ),
                    icon: const Icon(Icons.sms_outlined),
                    label: const Text('Log in with mobile number (OTP)'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: context.pg.body,
                      side: BorderSide(color: context.pg.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(PG.radius),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  PgPanel(
                    color: context.pg.surface,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: context.pg.body),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            "No Driver ID yet? Visit your TODA office with "
                            "your driver's license and tricycle franchise "
                            "to register.",
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: context.pg.body,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: context.pg.ink,
        ),
      );

  InputDecoration _decoration({
    required String hint,
    Widget? prefix,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(PG.radius),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: context.pg.muted),
      filled: true,
      fillColor: context.pg.canvas,
      prefixIcon: prefix,
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      constraints: const BoxConstraints(minHeight: 56),
      enabledBorder: border(context.pg.border),
      focusedBorder: border(context.pg.plum),
    );
  }
}
