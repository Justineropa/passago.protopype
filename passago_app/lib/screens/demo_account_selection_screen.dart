import 'package:flutter/material.dart';

import '../services/demo_auth_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class DemoAccountSelectionScreen extends StatefulWidget {
  const DemoAccountSelectionScreen({super.key});

  @override
  State<DemoAccountSelectionScreen> createState() =>
      _DemoAccountSelectionScreenState();
}

class _DemoAccountSelectionScreenState
    extends State<DemoAccountSelectionScreen> {
  String? _selectingAccountId;
  String? _error;
  bool _retryingFirebase = false;

  Future<void> _select(DemoAccount account) async {
    setState(() {
      _selectingAccountId = account.id;
      _error = null;
    });
    try {
      await AppScope.of(context).signInAs(account);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not open demo account: $error');
      }
    } finally {
      if (mounted) setState(() => _selectingAccountId = null);
    }
  }

  Future<void> _retryFirebase() async {
    setState(() {
      _retryingFirebase = true;
      _error = null;
    });
    try {
      await AppScope.of(context).retryFirebaseConnection();
    } catch (error) {
      if (mounted) setState(() => _error = 'Firebase retry failed: $error');
    } finally {
      if (mounted) setState(() => _retryingFirebase = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: pgAppBar(
        context,
        title: 'DEMO ACCOUNT',
        showLogo: false,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Center(child: PgWordmark(height: 44)),
                const SizedBox(height: 20),
                Text(
                  'Choose a driver',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: context.pg.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Select a demonstration account. No password or phone '
                  'sign-in is needed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: context.pg.body,
                  ),
                ),
                if (state.firebaseInitializationError != null) ...[
                  const SizedBox(height: 12),
                  PgPanel(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Firebase is not connected',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: context.pg.dangerText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          state.firebaseInitializationError!,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.pg.body,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed:
                                _retryingFirebase ? null : _retryFirebase,
                            child: _retryingFirebase
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Retry Firebase'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (state.firebaseConfigured) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cloud_done_outlined,
                        size: 16,
                        color: context.pg.successText,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Firebase connected',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.pg.successText,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                PgPanel(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.science_outlined, color: context.pg.plum),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'DEMO ONLY — this is a local account selector, '
                          'not secure production authentication.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            color: context.pg.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const SizedBox(height: 12),
                for (final account in state.demoAccounts) ...[
                  _DemoAccountTile(
                    account: account,
                    selected: account.id == state.driverId && state.signedIn,
                    loading: _selectingAccountId == account.id,
                    disabled: _selectingAccountId != null,
                    onTap: () => _select(account),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoAccountTile extends StatelessWidget {
  const _DemoAccountTile({
    required this.account,
    required this.selected,
    required this.loading,
    required this.disabled,
    required this.onTap,
  });

  final DemoAccount account;
  final bool selected;
  final bool loading;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PgPanel(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(PG.radius),
        onTap: disabled ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: context.pg.tint,
                foregroundColor: context.pg.plum,
                child: Text(account.bodyNumber
                    .substring(account.bodyNumber.length - 1)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.displayName,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: context.pg.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${account.id}  •  ${account.bodyNumber}',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.pg.body,
                      ),
                    ),
                  ],
                ),
              ),
              if (loading)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (selected)
                Icon(Icons.check_circle, color: context.pg.successText)
              else
                Icon(Icons.arrow_forward_ios, size: 16, color: context.pg.body),
            ],
          ),
        ),
      ),
    );
  }
}
