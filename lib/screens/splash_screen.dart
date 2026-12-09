import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// Shown while the stored session is checked on launch.
///
/// Without this the app would flash the login screen at someone who is
/// already signed in, every single launch.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(19),
              ),
              child: Icon(Icons.content_cut, size: 26, color: scheme.onPrimary),
            ),
            const SizedBox(height: AppSpacing.large),
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
