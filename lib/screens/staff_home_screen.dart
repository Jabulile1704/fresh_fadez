import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import '../providers/app_providers.dart';
import '../utils/constants.dart';

/// Where staff land.
///
/// A placeholder with real content behind it: the agenda, approvals and
/// availability management are Sprint 3. It exists now because role-aware
/// routing needs somewhere to send a stylist, and sending them to the client
/// booking shell would be wrong.
class StaffHomeScreen extends ConsumerWidget {
  const StaffHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).value;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.large),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user == null ? 'Staff' : 'Hello, ${user.firstName}',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                user == null ? '' : '${_roleLabel(user)} · After8 Hair Salon',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xlarge),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  border: Border.all(color: theme.colorScheme.outline),
                  borderRadius: BorderRadius.circular(AppRadius.xlarge),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.event_note_outlined,
                      size: 28,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: AppSpacing.medium),
                    Text("Today's agenda", style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Approving bookings, your week, availability and time '
                      'off arrive in Sprint 3. You are signed in with the '
                      'right role, so this is where they will appear.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              OutlinedButton(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Typed, not dynamic: `.name` on an enum comes from an extension, and
  // extensions do not dispatch through `dynamic` — it throws at runtime.
  String _roleLabel(AppUser user) => switch (user.role) {
    UserRole.owner => 'Owner',
    UserRole.stylist => 'Stylist',
    UserRole.client => 'Client',
  };
}
