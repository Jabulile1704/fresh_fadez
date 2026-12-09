import 'package:flutter/material.dart';

import '../data/api/api_exception.dart';
import '../utils/constants.dart';

/// An error the whole form failed on.
///
/// There is no error colour in the palette, so this reads through an icon, a
/// heavier border and bold text rather than through red. Shared by every
/// auth screen so a failure looks the same wherever it happens.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({required this.message, super.key});

  /// Turns whatever was thrown into something worth showing a person.
  factory ErrorBanner.forError(Object error, {Key? key}) {
    final api = ApiException.from(error);
    return ErrorBanner(
      key: key,
      message: api.isAuthFailure
          // The server deliberately gives the same answer for "no such user"
          // and "wrong password", so the app must not invent a sharper one.
          ? 'That email and password do not match.'
          : api.message,
    );
  }

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.onSurface, width: 1.5),
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 18, color: scheme.onSurface),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The matching positive note — a reset link sent, a password changed.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.mark_email_read_outlined,
            size: 18,
            color: scheme.onSurface,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
