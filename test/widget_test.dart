import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_fadez/data/repositories/appointment_repository.dart';
import 'package:fresh_fadez/data/repositories/auth_repository.dart';
import 'package:fresh_fadez/data/repositories/availability_repository.dart';
import 'package:fresh_fadez/data/repositories/catalog_repository.dart';
import 'package:fresh_fadez/main.dart';
import 'package:fresh_fadez/models/app_user.dart';
import 'package:fresh_fadez/models/appointment.dart';
import 'package:fresh_fadez/models/availability.dart';
import 'package:fresh_fadez/models/salon.dart';
import 'package:fresh_fadez/models/service.dart';
import 'package:fresh_fadez/models/stylist.dart';
import 'package:fresh_fadez/providers/app_providers.dart';
import 'package:fresh_fadez/screens/login_screen.dart';
import 'package:fresh_fadez/screens/staff_home_screen.dart';
import 'package:fresh_fadez/widgets/app_shell.dart';

/// Stand-ins for the repositories, so these tests never touch the keychain
/// or the network. Every repository the shell reaches for needs one — the
/// shell builds all four tabs at once inside an IndexedStack.
class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this._user);

  final AppUser? _user;

  @override
  Future<AppUser?> currentUser() async => _user;

  @override
  Future<AppUser> login({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<AppUser> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> logout() async {}

  @override
  Future<String?> requestPasswordReset(String email) async => null;

  @override
  Future<void> resetPassword({
    required String token,
    required String password,
  }) async {}
}

const _service = Service(
  id: 's1',
  name: 'Hair Cutting',
  category: 'Hair Services',
  priceCents: 4500,
  durationMinutes: 45,
  description: 'Cut and style',
  stylistIds: ['st1'],
);

const _stylist = Stylist(
  id: 'st1',
  userId: 'u-st1',
  fullName: 'Jabulile Mashibini',
  title: 'Senior Stylist',
);

class _FakeCatalogRepository implements CatalogRepository {
  @override
  Future<List<Service>> services() async => const [_service];

  @override
  Future<List<Stylist>> stylists({String? serviceId}) async => const [_stylist];

  @override
  Future<Stylist> stylist(String id) async => _stylist;

  @override
  Future<SalonInfo> salon() async => const SalonInfo(
    salon: SalonDetails(
      name: 'After8 Hair Salon',
      address: '123 Willows Street, Bloemfontein',
      phone: '+27 51 123 4567',
    ),
  );
}

class _FakeAppointmentRepository implements AppointmentRepository {
  _FakeAppointmentRepository(this._appointments);

  final List<Appointment> _appointments;

  @override
  Future<List<Appointment>> list() async => _appointments;

  @override
  Future<Appointment> create({
    required String serviceId,
    required DateTime startsAt,
    String? stylistId,
    String? notes,
  }) => throw UnimplementedError();

  @override
  Future<Appointment> reschedule({
    required String id,
    required DateTime startsAt,
    String? stylistId,
  }) => throw UnimplementedError();

  @override
  Future<Appointment> cancel({required String id, String? reason}) =>
      throw UnimplementedError();
}

class _FakeAvailabilityRepository implements AvailabilityRepository {
  @override
  Future<Availability> forDay({
    required String serviceId,
    required DateTime date,
    String? stylistId,
  }) async => const Availability(
    date: '2027-01-04',
    service: AvailabilityService(
      id: 's1',
      name: 'Hair Cutting',
      durationMinutes: 45,
      priceCents: 4500,
    ),
  );
}

Appointment _upcoming() {
  final start = DateTime.now().add(const Duration(days: 3));
  return Appointment(
    id: 'a1',
    status: AppointmentStatus.confirmed,
    startsAt: start,
    endsAt: start.add(const Duration(minutes: 45)),
    durationMinutes: 45,
    priceCents: 4500,
    serviceId: 's1',
    stylistId: 'st1',
    userId: 'u1',
    service: _service,
    stylist: const AppointmentStylist(
      id: 'st1',
      fullName: 'Jabulile Mashibini',
    ),
  );
}

Widget _app(AppUser? user, {List<Appointment> appointments = const []}) =>
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(_FakeAuthRepository(user)),
        catalogRepositoryProvider.overrideWithValue(_FakeCatalogRepository()),
        appointmentRepositoryProvider.overrideWithValue(
          _FakeAppointmentRepository(appointments),
        ),
        availabilityRepositoryProvider.overrideWithValue(
          _FakeAvailabilityRepository(),
        ),
      ],
      child: const FreshFadezApp(),
    );

const _client = AppUser(
  id: 'u1',
  email: 'client@example.com',
  fullName: 'Thabo Mokoena',
);

void main() {
  testWidgets('with no stored session the app lands on the login screen', (
    tester,
  ) async {
    await tester.pumpWidget(_app(null));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Fresh\nFadez'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('a restored client session goes straight to the booking shell', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_client));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
    for (final label in ['Home', 'Services', 'Bookings', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('the greeting uses the signed-in user, not sample data', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_client));
    await tester.pumpAndSettle();

    expect(find.textContaining('Thabo'), findsWidgets);
    expect(find.textContaining('Jabulile Mashibini'), findsNothing);
  });

  testWidgets('an upcoming booking from the API shows on the home screen', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_client, appointments: [_upcoming()]));
    await tester.pumpAndSettle();

    expect(find.text('NEXT UP'), findsOneWidget);
    expect(find.text('Hair Cutting'), findsWidgets);
    expect(find.text('CONFIRMED'), findsOneWidget);
  });

  testWidgets('with no bookings the home screen offers to make one', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_client));
    await tester.pumpAndSettle();

    expect(find.text('Nothing booked'), findsOneWidget);
    expect(find.text('Book a slot'), findsWidgets);
  });

  testWidgets('a stylist gets the staff shell, not the client one', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const AppUser(
          id: 'u2',
          email: 'oscar@example.com',
          fullName: 'Oscar Poco',
          role: UserRole.stylist,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StaffHomeScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(find.text('Hello, Oscar'), findsOneWidget);
  });

  testWidgets('the sign-in form refuses to submit an empty password', (
    tester,
  ) async {
    await tester.pumpWidget(_app(null));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).first,
      'someone@example.com',
    );
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Password is required'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
