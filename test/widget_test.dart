import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_fadez/data/repositories/auth_repository.dart';
import 'package:fresh_fadez/main.dart';
import 'package:fresh_fadez/models/app_user.dart';
import 'package:fresh_fadez/providers/app_providers.dart';
import 'package:fresh_fadez/screens/login_screen.dart';
import 'package:fresh_fadez/screens/staff_home_screen.dart';
import 'package:fresh_fadez/widgets/app_shell.dart';

/// A stand-in for the real repository, so these tests never touch the
/// keychain or the network.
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
  Future<void> requestPasswordReset(String email) async {}

  @override
  Future<void> resetPassword({
    required String token,
    required String password,
  }) async {}
}

Widget _app(AppUser? user) => ProviderScope(
  overrides: [
    authRepositoryProvider.overrideWithValue(_FakeAuthRepository(user)),
  ],
  child: const FreshFadezApp(),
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
    await tester.pumpWidget(
      _app(
        const AppUser(
          id: 'u1',
          email: 'client@example.com',
          fullName: 'Thabo Mokoena',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
    for (final label in ['Home', 'Services', 'Bookings', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }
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
