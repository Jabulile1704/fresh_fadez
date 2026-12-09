import 'package:flutter/material.dart';

import '../models/service.dart';
import '../utils/constants.dart';
import '../utils/money.dart';

/// Picks an icon for a service.
///
/// Keyed on the category and name rather than the id: the ids used to be
/// `s1`..`s4` from sample data and are now server UUIDs, so an id-keyed map
/// silently fell through to one generic icon for everything.
IconData iconForService(Service service) {
  final name = service.name.toLowerCase();
  if (name.contains('colour') || name.contains('color')) {
    return Icons.water_drop_outlined;
  }
  if (name.contains('cut') || name.contains('fade') || name.contains('braid')) {
    return Icons.content_cut;
  }
  if (name.contains('nail') ||
      name.contains('manicure') ||
      name.contains('pedicure')) {
    return Icons.brush_outlined;
  }
  if (name.contains('facial') || name.contains('skin')) {
    return Icons.face_retouching_natural_outlined;
  }
  if (name.contains('makeup') || name.contains('bridal')) {
    return Icons.auto_awesome_outlined;
  }

  return switch (service.category.toLowerCase()) {
    'hair services' => Icons.content_cut,
    'skincare' => Icons.face_retouching_natural_outlined,
    'nails' => Icons.brush_outlined,
    'makeup' => Icons.auto_awesome_outlined,
    _ => Icons.spa_outlined,
  };
}

/// One service in a list: icon tile, name, duration, price.
class ServiceRow extends StatelessWidget {
  const ServiceRow({
    required this.service,
    required this.onTap,
    this.showDivider = true,
    super.key,
  });

  final Service service;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          border: showDivider
              ? Border(bottom: BorderSide(color: scheme.outlineVariant))
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.medium),
              ),
              child: Icon(
                iconForService(service),
                size: 20,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(width: AppSpacing.medium - 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    service.name,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontSize: AppFontSize.body,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    service.formattedDuration,
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
            Text(
              Money.fromCents(service.priceCents),
              style: theme.textTheme.labelLarge?.copyWith(
                fontSize: AppFontSize.body,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
