import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/destinations.dart';
import '../../core/database/database_types.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/auth/data/demo_account.dart';
import '../../features/auth/domain/auth_validation.dart';
import '../../features/auth/domain/session_repository.dart';
import '../../features/profile/application/account_profile_controller.dart';
import '../../features/profile/domain/user_repository.dart';
import '../../theme/app_theme.dart';
import '../auth/login_screen.dart';

class AccountDetailsScreen extends ConsumerStatefulWidget {
  const AccountDetailsScreen({super.key});

  @override
  ConsumerState<AccountDetailsScreen> createState() =>
      _AccountDetailsScreenState();
}

class _AccountDetailsScreenState extends ConsumerState<AccountDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _bioController = TextEditingController();
  bool _isEditing = false;

  DemoAccountStore get _account => ref.read(demoAccountProvider);

  void _editProfile(AppSession session, DemoAccountStore? demo) {
    _nameController.text = demo?.name ?? session.displayName;
    _emailController.text = demo?.email ?? session.email;
    _bioController.text = session.profile?.bio ?? '';
    setState(() => _isEditing = true);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile(AppSession session, DemoAccountStore? demo) async {
    if (!_formKey.currentState!.validate()) return;
    final displayName = _nameController.text.trim();
    try {
      if (demo != null) {
        demo.updateProfile(name: displayName, email: _emailController.text);
      } else {
        await ref
            .read(accountProfileControllerProvider.notifier)
            .save(
              session.accountId,
              UserProfilePatch(
                displayName: displayName,
                bio: _bioController.text.trim(),
              ),
            );
      }
      if (!mounted ||
          ref.read(activeSessionProvider)?.accountId != session.accountId) {
        return;
      }
      setState(() => _isEditing = false);
      _notice('Profile details saved.');
    } on DatabaseFailure catch (failure) {
      if (!mounted) return;
      _notice(switch (failure.issue) {
        DatabaseIssue.accountChanged ||
        DatabaseIssue.unauthenticated => 'Your session changed. Sign in again.',
        DatabaseIssue.permissionDenied => 'You can only edit your own profile.',
        _ => 'The profile changes could not be confirmed. Try again.',
      });
    }
  }

  void _notice(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _requestPasswordReset(AppSession session) async {
    final sent = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordResetDialog(accountId: session.accountId),
    );
    if (mounted &&
        sent == true &&
        ref.read(activeSessionProvider)?.accountId == session.accountId) {
      _notice('A password reset link was requested.');
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'This removes your demo account from this prototype. You can register again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) return;

    final router = GoRouter.of(context);
    _account.deleteAccount();
    router.goNamed(AppRoute.login.name, extra: LoginMessage.accountDeleted);
  }

  Future<void> _verify(AppSession session, {required bool refresh}) async {
    final actions = ref.read(authActionsProvider.notifier);
    try {
      final verified = await actions.run((repository) async {
        if (refresh) return repository.checkEmailVerified(session.accountId);
        await repository.sendVerification(session.accountId);
        return false;
      });
      if (!mounted ||
          verified == null ||
          ref.read(activeSessionProvider)?.accountId != session.accountId) {
        return;
      }
      if (verified) {
        ref
            .read(sessionControllerProvider.notifier)
            .confirmEmailVerified(session.accountId);
      }
      final message = refresh
          ? verified
                ? 'Email verified.'
                : 'Use the verification link, then check again.'
          : 'Verification link requested. Open it to verify your email.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } on AuthFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(activeSessionProvider);
    if (session == null) return const SizedBox.shrink();
    final demo = ref.watch(prototypeIdentityProvider) ? _account : null;
    final name = demo?.name ?? session.displayName;
    final email = demo?.email ?? session.email;
    final verified = session.emailVerified;
    final busy = ref.watch(authActionsProvider);
    final saving = demo == null && ref.watch(accountProfileControllerProvider);
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account details'),
        leading: IconButton(
          onPressed: () => AppRoute.profile.popOrGo(context),
          tooltip: 'Back to profile',
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.outline),
                    ),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 38,
                          backgroundColor: AppColors.mint,
                          child: Text(
                            initials.isEmpty ? 'U' : initials,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          name,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_isEditing)
                    Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _nameController,
                            enabled: !saving,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: AuthValidation.name,
                          ),
                          const SizedBox(height: 14),
                          if (demo != null)
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              validator: AuthValidation.email,
                            )
                          else
                            TextFormField(
                              controller: _bioController,
                              enabled: !saving,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Bio',
                                alignLabelWithHint: true,
                              ),
                              validator: (value) =>
                                  (value?.trim().runes.length ?? 0) > 1000
                                  ? 'Use at most 1,000 characters.'
                                  : null,
                            ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: saving
                                ? null
                                : () => _saveProfile(session, demo),
                            icon: const Icon(Icons.check_rounded),
                            label: Text(
                              saving ? 'Saving profile…' : 'Save profile',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: saving
                                ? null
                                : () => setState(() => _isEditing = false),
                            child: const Text('Cancel editing'),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _AccountInfoRow(
                      icon: Icons.person_outline_rounded,
                      label: 'Full name',
                      value: name,
                    ),
                    const SizedBox(height: 12),
                    _AccountInfoRow(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: email,
                    ),
                    if (demo != null) ...[
                      const SizedBox(height: 12),
                      const _AccountInfoRow(
                        icon: Icons.person_outline_rounded,
                        label: 'Account role',
                        value: DemoAccountStore.accountRole,
                      ),
                    ],
                    if (session.profile?.bio case final bio?
                        when bio.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _AccountInfoRow(
                        icon: Icons.short_text_rounded,
                        label: 'Bio',
                        value: bio,
                      ),
                    ],
                    const SizedBox(height: 22),
                    OutlinedButton.icon(
                      onPressed: busy || saving
                          ? null
                          : () => _editProfile(session, demo),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit profile'),
                    ),
                    if (demo == null) ...[
                      const SizedBox(height: 14),
                      _AccountInfoRow(
                        icon: Icons.mark_email_read_outlined,
                        label: 'Email verification',
                        value: verified ? 'Verified' : 'Verification pending',
                      ),
                      if (!verified) ...[
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: busy
                              ? null
                              : () => _verify(session, refresh: false),
                          child: const Text('Send verification link'),
                        ),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => _verify(session, refresh: true),
                          child: const Text('Check verification'),
                        ),
                      ],
                      if (email.isNotEmpty)
                        OutlinedButton(
                          onPressed: busy
                              ? null
                              : () => _requestPasswordReset(session),
                          child: const Text('Send password reset link'),
                        ),
                      if (busy) const LinearProgressIndicator(),
                      const SizedBox(height: 12),
                      const _AccountInfoRow(
                        icon: Icons.lock_outline_rounded,
                        label: 'Account deletion',
                        value:
                            'Deletion requires an approved privacy and retention policy.',
                      ),
                    ],
                  ],
                  if (demo != null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _confirmDeleteAccount,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Delete account'),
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
}

class _PasswordResetDialog extends ConsumerStatefulWidget {
  const _PasswordResetDialog({required this.accountId});

  final String accountId;

  @override
  ConsumerState<_PasswordResetDialog> createState() =>
      _PasswordResetDialogState();
}

class _PasswordResetDialogState extends ConsumerState<_PasswordResetDialog> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (ref.read(authActionsProvider) || !_form.currentState!.validate()) {
      return;
    }
    final password = _password.text;
    _password.clear();
    setState(() => _error = null);
    try {
      final sent = await ref.read(authActionsProvider.notifier).run((
        repo,
      ) async {
        await repo.sendAccountPasswordReset(widget.accountId, password);
        return true;
      });
      if (mounted && sent == true) Navigator.of(context).pop(true);
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(authActionsProvider);
    return AlertDialog(
      title: const Text('Confirm your password'),
      scrollable: true,
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _password,
          enabled: !busy,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: const [AutofillHints.password],
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _confirm(),
          validator: AuthValidation.password,
          decoration: InputDecoration(
            labelText: 'Current password',
            errorText: _error,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : _confirm,
          child: Text(busy ? 'Confirming…' : 'Confirm and send'),
        ),
      ],
    );
  }
}

class _AccountInfoRow extends StatelessWidget {
  const _AccountInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.mint.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(value, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
