import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';
import 'shift_gate.dart';

/// Create a driver account: name, body number, email and password.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _bodyNoController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [
      _nameController,
      _bodyNoController,
      _emailController,
      _passwordController,
    ]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _nameController.dispose();
    _bodyNoController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _canRegister =>
      !_busy &&
      _nameController.text.trim().length >= 2 &&
      _bodyNoController.text.trim().isNotEmpty &&
      _emailController.text.trim().contains('@') &&
      _passwordController.text.length >= 6;

  Future<void> _register() async {
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await state.register(
      name: _nameController.text.trim(),
      bodyNo: _bodyNoController.text.trim(),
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
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const ShiftGate()),
      (route) => route.isFirst,
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: context.pg.ink,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: pgAppBar(
        context,
        title: '',
        showLogo: false,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Create account',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: context.pg.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Register as a tricycle driver to join the queue.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: context.pg.body,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _label('Full name'),
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: authFieldDecoration(
                      context,
                      hint: 'Juan Dela Cruz',
                      prefix: Icon(Icons.person_outline,
                          color: context.pg.body),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _label('Tricycle body number'),
                  TextField(
                    controller: _bodyNoController,
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.next,
                    decoration: authFieldDecoration(
                      context,
                      hint: '127',
                      prefix:
                          Icon(Icons.badge_outlined, color: context.pg.body),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _label('Email'),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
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
                  TextField(
                    controller: _passwordController,
                    obscureText: !_showPassword,
                    textInputAction: TextInputAction.done,
                    decoration: authFieldDecoration(
                      context,
                      hint: 'At least 6 characters',
                      prefix: Icon(Icons.lock_outline, color: context.pg.body),
                      suffix: IconButton(
                        tooltip:
                            _showPassword ? 'Hide password' : 'Show password',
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
                  const SizedBox(height: 16),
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
                    label: _busy ? 'Creating account...' : 'Create account',
                    onPressed: _canRegister ? _register : null,
                    height: 52,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
