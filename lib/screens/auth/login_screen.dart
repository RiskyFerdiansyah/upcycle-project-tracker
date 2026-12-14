import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/destinations.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/auth/domain/auth_validation.dart';
import '../../features/auth/domain/session_repository.dart';
import '../../layouts/page_gutter.dart';
import '../../theme/app_theme.dart';
import 'auth_submit_button.dart';

enum LoginMessage {
  accountDeleted('Your account was deleted. Register to create a new one.');

  const LoginMessage(this.text);

  final String text;
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({this.message, this.returnTo, super.key});

  final String? message;
  final String? returnTo;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _resetting = false;
  String? _notice;
  String? _loginError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(authActionsProvider) || !_formKey.currentState!.validate()) {
      return;
    }
    final email = _emailController.text.trim();
    final actions = ref.read(authActionsProvider.notifier);
    setState(() {
      _loginError = null;
      _notice = null;
    });
    try {
      if (_resetting) {
        await actions.run((repository) => repository.sendPasswordReset(email));
        if (mounted) {
          setState(
            () => _notice =
                'If an account uses this email, a password reset link will be sent.',
          );
        }
      } else {
        final password = _passwordController.text;
        _passwordController.clear();
        await actions.run(
          (repository) => repository.signIn(email: email, password: password),
        );
      }
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _loginError = failure.message);
    }
  }

  void _toggleRecovery() {
    _passwordController.clear();
    setState(() {
      _resetting = !_resetting;
      _loginError = null;
      _notice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(authActionsProvider);
    final prototype = ref.watch(prototypeIdentityProvider);
    return Scaffold(
      body: SafeArea(
        child: PageGutter(
          maxWidth: AppSize.formWidth,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(
                top: AppSpacing.md,
                bottom: AppSpacing.xxl,
              ),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      onPressed: busy
                          ? null
                          : () => AppRoute.onboarding.popOrGo(context),
                      tooltip: 'Back to introduction',
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: AppColors.mint,
                        borderRadius: AppRadius.dialog,
                      ),
                      child: const Icon(
                        Icons.recycling_rounded,
                        color: AppColors.primary,
                        size: 42,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    _resetting ? 'Reset your password' : 'Welcome back',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _resetting
                        ? 'Enter the email you use to sign in.'
                        : 'Sign in to find your next upcycling idea.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  if (widget.message != null) ...[
                    const SizedBox(height: 16),
                    _LoginMessage(message: widget.message!),
                  ],
                  const SizedBox(height: 20),
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _emailController,
                          enabled: !busy,
                          onChanged: (_) => setState(() => _loginError = null),
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: AuthValidation.email,
                        ),
                        if (!_resetting) ...[
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            enabled: !busy,
                            obscureText: true,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            onFieldSubmitted: (_) => _submit(),
                            decoration: const InputDecoration(
                              labelText: 'Password',
                              prefixIcon: Icon(Icons.lock_outline_rounded),
                            ),
                            validator: AuthValidation.password,
                          ),
                        ],
                        const SizedBox(height: 24),
                        AuthSubmitButton(
                          busy: busy,
                          onPressed: _submit,
                          label: _resetting ? 'Send reset link' : 'Login',
                        ),
                      ],
                    ),
                  ),
                  if (_loginError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _loginError!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  if (_notice != null) ...[
                    const SizedBox(height: 12),
                    _LoginMessage(message: _notice!),
                  ],
                  if (!prototype)
                    TextButton(
                      onPressed: busy ? null : _toggleRecovery,
                      child: Text(
                        _resetting ? 'Back to sign in' : 'Forgot password?',
                      ),
                    ),
                  if (!_resetting)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => context.pushNamed(
                              AppRoute.register.name,
                              queryParameters: {
                                if (widget.returnTo != null)
                                  'from': widget.returnTo!,
                              },
                            ),
                      child: const Text('New here? Create an account'),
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

class _LoginMessage extends StatelessWidget {
  const _LoginMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: AppColors.primary),
      ),
    );
  }
}
