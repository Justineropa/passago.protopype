import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'register_screen.dart';
import 'shift_gate.dart';

/// Screen 2 of 6: Driver Login.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_refresh);
    _passwordController.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _canLogIn =>
      !_busy &&
      _emailController.text.trim().contains('@') &&
      _passwordController.text.length >= 6;

  Future<void> _logIn() async {
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await state.logIn(
      email: _emailController.text,
      password: _passwordController.text,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const ShiftGate()),
    );
  }

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Type your email above first, then tap '
          '"Forgot password?".');
      return;
    }
    final state = AppScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await state.sendPasswordReset(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      showInfoSnack(
        context,
        'If $email has an account, a reset link is on its way. '
        'Check your inbox and spam folder.',
      );
    }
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
              'Log in with the email and password you registered with.',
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
                    'Sign in with your PassaGo account.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: context.pg.body,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _label('Email'),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    decoration: authFieldDecoration(
                      context,
                      hint: 'name@example.com',
                      prefix:
                          Icon(Icons.mail_outline, color: context.pg.body),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _label('Password'),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _passwordController,
                    obscureText: !_showPassword,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      if (_canLogIn) _logIn();
                    },
                    decoration: authFieldDecoration(
                      context,
                      hint: 'At least 6 characters',
                      prefix: Icon(Icons.lock_outline, color: context.pg.body),
                      suffix: IconButton(
                        tooltip: _showPassword ? 'Hide password' : 'Show password',
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : _forgotPassword,
                      child: const Text('Forgot password?'),
                    ),
                  ),
                  if (_error != null) ...[
                    PgPanel(
                      color: context.pg.dangerFill,
                      borderColor: context.pg.dangerFill,
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: context.pg.dangerText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  PgButton(
                    label: _busy ? 'Please wait...' : 'Log in',
                    onPressed: _canLogIn ? _logIn : null,
                    height: 52,
                  ),
                  const SizedBox(height: 8),
                  PgButton(
                    label: 'Create an account',
                    outlined: true,
                    height: 52,
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const RegisterScreen(),
                              ),
                            ),
                  ),
                  if (!AppScope.of(context).accountsAvailable) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Accounts are not available right now (no connection '
                      'to the account service).',
                      style: TextStyle(fontSize: 13, color: context.pg.muted),
                    ),
                  ],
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
}

/// Text-field look shared by the login and register screens.
InputDecoration authFieldDecoration(
  BuildContext context, {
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
