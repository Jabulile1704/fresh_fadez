import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/service.dart';
import '../providers/app_providers.dart';
import '../utils/constants.dart';
import '../widgets/async_view.dart';
import '../widgets/service_row.dart';

/// The Services tab: the salon's live price list, grouped by category.
class ServicesScreen extends ConsumerWidget {
  const ServicesScreen({required this.onStartBooking, super.key});

  final void Function(Service service) onStartBooking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final services = ref.watch(servicesProvider);

    return SafeArea(
      bottom: false,
      child: AsyncView<List<Service>>(
        value: services,
        onRetry: () => ref.invalidate(servicesProvider),
        builder: (list) {
          final categories = list
              .map((service) => service.category)
              .toSet()
              .toList();

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(servicesProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.large,
                AppSpacing.large,
                AppSpacing.large,
                AppSpacing.navClearance,
              ),
              children: [
                Text('Services', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(
                  'Prices include VAT. Pay in the chair.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 26),
                for (final category in categories) ...[
                  Text(
                    category.toUpperCase(),
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(height: 6),
                  for (final service in list.where(
                    (s) => s.category == category,
                  ))
                    ServiceRow(
                      service: service,
                      onTap: () => onStartBooking(service),
                      showDivider:
                          service !=
                          list.where((s) => s.category == category).last,
                    ),
                  const SizedBox(height: 24),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
