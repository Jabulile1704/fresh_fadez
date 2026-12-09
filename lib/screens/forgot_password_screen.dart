import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/api/api_exception.dart';
import '../providers/app_providers.dart';
import '../routes/app_routes.dart';
import '../utils/constants.dart';
import '../widgets/app_text_field.dart';
import '../widgets/error_banner.dart';

/// Asking for a password reset.
///
/// The screen deliberately says the same thing whether or not the address is
/// registered, because the server does. Saying "no such account" here would
/// hand anyone a way to test which of the salon's clients have accounts.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _submitting = false;
  bool _sent = false;
  String? _formError;
  String? _devToken;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _formError = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _submitting = true);
    try {
      final token = await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(_emailController.text.trim());
      if (!mounted) {
        return;
      }
      setState(() {
        _sent = true;
        _devToken = token;
      });
    } on Object catch (error) {
      if (mounted) {
        setState(() => _formError = ApiException.from(error).message);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reset your\npassword',
                  style: theme.textTheme.displaySmall,
                ),
                const SizedBox(height: 12),
                Text(
                  'Tell us the email on your account and we will send a '
                  'reset link.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 32),
                AppTextField(
                  controller: _emailController,
                  label: 'Email',
                  hint: 'you@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return AppMessages.emailRequired;
                    }
                    if (!RegExp(
                      ValidationPatterns.emailPattern,
                    ).hasMatch(value.trim())) {
                      return AppMessages.invalidEmail;
                    }
                    return null;
                  },
                ),
                if (_formError != null) ...[
                  const SizedBox(height: AppSpacing.medium),
                  ErrorBanner(message: _formError!),
                ],
                if (_sent) ...[
                  const SizedBox(height: AppSpacing.medium),
                  const NoticeBanner(
                    message:
                        'If that email is registered, a reset link is '
                        'on its way.',
                  ),
                ],
                const SizedBox(height: 28),
                ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : Text(_sent ? 'Send again' : 'Send reset link'),
                ),
                const SizedBox(height: 18),
                OutlinedButton(
                  onPressed: () =>
                      context.go(AppRoutes.resetPassword, extra: _devToken),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: scheme.outline),
                  ),
                  child: const Text('I have a reset code'),
                ),
                if (_devToken != null) ...[
                  const SizedBox(height: AppSpacing.medium),
                  Text(
                    'Development build: the reset code has been filled in '
                    'for you, because no email provider is wired up yet.',
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
