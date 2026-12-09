import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api/api_exception.dart';
import '../models/appointment.dart';
import '../models/service.dart';
import '../providers/app_providers.dart';
import '../screens/appointment_screen.dart';
import '../screens/booking_screen.dart';
import '../screens/home_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/services_screen.dart';
import '../utils/constants.dart';
import 'glass_bottom_nav.dart';

/// The signed-in client shell: four tabs behind a floating glass bar, with
/// the booking flow pushed over the top of it.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const List<GlassNavItem> _navItems = [
    GlassNavItem(icon: Icons.home_outlined, label: 'Home'),
    GlassNavItem(icon: Icons.content_cut, label: 'Services'),
    GlassNavItem(icon: Icons.calendar_today_outlined, label: 'Bookings'),
    GlassNavItem(icon: Icons.person_outline, label: 'Profile'),
  ];

  int _index = 0;

  /// Runs the two-step flow. The booking itself is created by the server in
  /// step 2, so there is nothing to fabricate here — just refresh the list
  /// and show the result.
  Future<void> _startBooking([Service? service]) async {
    final booked = await Navigator.of(context).push<Appointment>(
      MaterialPageRoute<Appointment>(
        builder: (context) => BookingScreen(initialService: service),
      ),
    );
    if (booked == null || !mounted) {
      return;
    }

    ref.invalidate(appointmentsProvider);
    setState(() => _index = 2);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${AppMessages.bookingSuccess} for ${booked.dateLabel} at '
            '${booked.timeLabel}. The salon will confirm shortly.',
          ),
        ),
      );
  }

  Future<void> _cancel(Appointment appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: Text(
          '${appointment.serviceName} with ${appointment.stylistName} on '
          '${appointment.dateLabel} at ${appointment.timeLabel}.\n\n'
          'Cancelling close to the appointment may be charged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    try {
      await ref.read(appointmentRepositoryProvider).cancel(id: appointment.id);
      if (!mounted) {
        return;
      }
      // The slot is free again on the server, so anything showing
      // availability has to be re-asked.
      ref
        ..invalidate(appointmentsProvider)
        ..invalidate(availabilityProvider);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Booking cancelled.')));
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  /// Clearing the session is enough: the router watches auth and sends us
  /// to the login screen without anyone calling Navigator.
  void _signOut() => ref.read(authControllerProvider.notifier).signOut();

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    if (user == null) {
      // The router is already on its way to the login screen.
      return const Scaffold(body: SizedBox.shrink());
    }

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(
            index: _index,
            children: [
              HomeScreen(
                user: user,
                onStartBooking: _startBooking,
                onSeeAllServices: () => setState(() => _index = 1),
              ),
              ServicesScreen(onStartBooking: _startBooking),
              AppointmentsScreen(
                onReschedule: (appointment) => _startBooking(),
                onCancel: _cancel,
                onStartBooking: _startBooking,
              ),
              ProfileScreen(user: user, onSignOut: _signOut),
            ],
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: GlassBottomNav(
              items: _navItems,
              currentIndex: _index,
              onTabSelected: (index) => setState(() => _index = index),
              onBookPressed: _startBooking,
            ),
          ),
        ],
      ),
    );
  }
}
