import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/api/api_exception.dart';
import '../models/appointment.dart';
import '../models/availability.dart';
import '../models/booking_draft.dart';
import '../providers/app_providers.dart';
import '../utils/constants.dart';
import '../utils/money.dart';
import '../widgets/async_view.dart';
import '../widgets/glass_action_bar.dart';

/// Step 2 of the booking flow: which day, which slot.
///
/// Slots come from `GET /availability`, which is the only thing that knows
/// what is genuinely free. The grid never invents a slot and never greys one
/// out on a guess — a day with nothing to offer shows the server's own
/// reason instead of an empty box.
class TimeSlotsScreen extends ConsumerStatefulWidget {
  const TimeSlotsScreen({required this.draft, this.rescheduleOf, super.key});

  final BookingDraft draft;

  /// When set, confirming moves this existing booking instead of creating a
  /// new one. The picker is identical either way — a reschedule is the same
  /// question as a booking, asked about a booking that already exists.
  final Appointment? rescheduleOf;

  @override
  ConsumerState<TimeSlotsScreen> createState() => _TimeSlotsScreenState();
}

class _TimeSlotsScreenState extends ConsumerState<TimeSlotsScreen> {
  late BookingDraft _draft = widget.draft.date == null
      ? widget.draft.copyWith(date: _days.first)
      : widget.draft;

  /// Built per instance rather than once per process. As a `static final`
  /// it was computed at first use and never again, so an app left open
  /// overnight still offered yesterday's fortnight — including a "tomorrow"
  /// that had already passed.
  late final List<DateTime> _days = _buildDays();
  bool _booking = false;

  static List<DateTime> _buildDays() {
    final today = DateTime.now();
    return [
      for (var i = 1; i <= 14; i++)
        DateTime(today.year, today.month, today.day + i),
    ];
  }

  AvailabilityQuery get _query => AvailabilityQuery(
    serviceId: _draft.service!.id,
    date: _draft.date!,
    stylistId: _draft.stylist?.id,
  );

  void _selectDay(DateTime day) {
    // A slot free on one day is not free on another, so the choice resets.
    setState(() => _draft = _draft.copyWith(date: day, clearSlot: true));
  }

  bool get _isReschedule => widget.rescheduleOf != null;

  /// Books the chosen slot, or moves an existing booking onto it.
  ///
  /// The interesting path is the unhappy one. Somebody else can take the slot
  /// between the availability call and this request — the server rejects that
  /// with SLOT_TAKEN, and the right response is to refresh the grid and ask
  /// again, not to show a generic failure or, worse, pretend it worked.
  /// Rescheduling carries the same guarantee: the server will not release the
  /// old slot until the new one is held.
  Future<void> _confirm() async {
    final slot = _draft.slot;
    final service = _draft.service;
    if (slot == null || service == null) {
      return;
    }

    setState(() => _booking = true);
    try {
      final repository = ref.read(appointmentRepositoryProvider);
      final existing = widget.rescheduleOf;
      final booked = existing == null
          ? await repository.create(
              serviceId: service.id,
              startsAt: slot.startsAt,
              stylistId: _draft.stylist?.id,
            )
          : await repository.reschedule(
              id: existing.id,
              startsAt: slot.startsAt,
              stylistId: _draft.stylist?.id,
            );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(booked);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _booking = false;
        if (error.isSlotTaken) {
          _draft = _draft.copyWith(clearSlot: true);
        }
      });
      if (error.isSlotTaken) {
        ref.invalidate(availabilityProvider(_query));
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              error.isSlotTaken
                  ? 'Someone just took that slot. Here are the times still '
                        'free.'
                  : error.message,
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = _draft.service!;
    final salon = ref.watch(salonProvider).value;
    final availability = ref.watch(availabilityProvider(_query));

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        leading: const BackButton(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.large),
            child: Center(
              child: Text(
                _isReschedule ? 'Move booking' : 'Step 2 of 2',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: AppFontWeight.semiBold,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.large),
            child: Row(
              children: [
                for (var i = 1; i <= 2; i++)
                  Expanded(
                    child: Container(
                      height: 3,
                      margin: EdgeInsets.only(right: i == 2 ? 0 : 6),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.large,
              AppSpacing.large,
              AppSpacing.large,
              0,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _isReschedule ? 'Move it to when?' : 'When suits you?',
                style: theme.textTheme.headlineMedium,
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 74,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.large),
              itemCount: _days.length,
              separatorBuilder: (context, index) => const SizedBox(width: 9),
              itemBuilder: (context, index) {
                final day = _days[index];
                return _DayChip(
                  day: day,
                  selected: _sameDay(day, _draft.date),
                  closed: salon?.isClosedOn(day) ?? false,
                  onTap: () => _selectDay(day),
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: AsyncView<Availability>(
              value: availability,
              onRetry: () => ref.invalidate(availabilityProvider(_query)),
              builder: (data) => data.isEmpty
                  ? _NothingFree(reason: data.reason)
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 190),
                      children: [
                        if (data.morning.isNotEmpty)
                          _SlotGroup(
                            title: 'Morning',
                            slots: data.morning,
                            selected: _draft.slot,
                            onSelect: (slot) => setState(
                              () => _draft = _draft.copyWith(slot: slot),
                            ),
                          ),
                        if (data.morning.isNotEmpty &&
                            data.afternoon.isNotEmpty)
                          const SizedBox(height: 24),
                        if (data.afternoon.isNotEmpty)
                          _SlotGroup(
                            title: 'Afternoon',
                            slots: data.afternoon,
                            selected: _draft.slot,
                            onSelect: (slot) => setState(
                              () => _draft = _draft.copyWith(slot: slot),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: GlassActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _draft.slot == null
                            ? AppMessages.selectTime
                            : '${DateFormat('EEE d MMM').format(_draft.date!)}'
                                  ' · ${_draft.slot!.timeLabel}',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${service.name} with ${_draft.stylistSentence}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
                Text(
                  Money.fromCents(service.priceCents),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: AppFontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _draft.isComplete && !_booking ? _confirm : null,
              child: _booking
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: theme.colorScheme.onPrimary,
                      ),
                    )
                  : Text(_isReschedule ? 'Move booking' : 'Confirm booking'),
            ),
          ],
        ),
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime? b) =>
      b != null && a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Why a day has nothing, in the server's own words.
class _NothingFree extends StatelessWidget {
  const _NothingFree({required this.reason});

  final UnavailableReason? reason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xlarge,
          0,
          AppSpacing.xlarge,
          120,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_busy_outlined,
              size: 38,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.medium),
            Text('Nothing free', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              reason?.message ?? 'Try another day.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.selected,
    required this.closed,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final bool closed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final Color background;
    final Color foreground;
    final Color mutedForeground;
    if (selected) {
      background = scheme.primary;
      foreground = scheme.onPrimary;
      mutedForeground = scheme.onPrimary.withValues(alpha: 0.7);
    } else if (closed) {
      background = scheme.surfaceContainerHighest;
      foreground = AppColors.grey400;
      mutedForeground = AppColors.grey400;
    } else {
      background = Colors.transparent;
      foreground = scheme.onSurface;
      mutedForeground = scheme.onSurfaceVariant;
    }

    return Semantics(
      selected: selected,
      enabled: !closed,
      child: GestureDetector(
        onTap: closed ? null : onTap,
        child: Container(
          width: 50,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: background,
            border: selected || closed
                ? null
                : Border.all(color: scheme.outline),
            borderRadius: BorderRadius.circular(AppRadius.large - 2),
          ),
          child: Column(
            children: [
              Text(
                DateFormat('E').format(day).toUpperCase(),
                style: TextStyle(
                  fontSize: AppFontSize.caption,
                  fontWeight: AppFontWeight.medium,
                  color: mutedForeground,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                DateFormat('dd').format(day),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: selected
                      ? AppFontWeight.bold
                      : AppFontWeight.semiBold,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotGroup extends StatelessWidget {
  const _SlotGroup({
    required this.title,
    required this.slots,
    required this.selected,
    required this.onSelect,
  });

  final String title;
  final List<AvailableSlot> slots;
  final AvailableSlot? selected;
  final ValueChanged<AvailableSlot> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.large),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title.toUpperCase(), style: theme.textTheme.labelSmall),
              const SizedBox(width: 10),
              Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
            ],
          ),
          const SizedBox(height: 13),
          LayoutBuilder(
            builder: (context, constraints) {
              final cellWidth = (constraints.maxWidth - 18) / 3;
              return Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (final slot in slots)
                    SizedBox(
                      width: cellWidth,
                      height: 46,
                      child: _SlotChip(
                        slot: slot,
                        selected: slot.startsAt == selected?.startsAt,
                        onTap: () => onSelect(slot),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.slot,
    required this.selected,
    required this.onTap,
  });

  final AvailableSlot slot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: selected ? scheme.primary : null,
            border: selected ? null : Border.all(color: scheme.outline),
            borderRadius: BorderRadius.circular(AppRadius.medium),
            boxShadow: selected ? AppShadows.card : null,
          ),
          child: Center(
            child: Text(
              slot.timeLabel,
              style: TextStyle(
                fontSize: AppFontSize.label + 1,
                fontWeight: selected
                    ? AppFontWeight.bold
                    : AppFontWeight.semiBold,
                color: selected ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
