import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_fadez/models/app_user.dart';
import 'package:fresh_fadez/routes/app_router.dart';
import 'package:fresh_fadez/routes/app_routes.dart';

/// The redirect decides what every launch shows, and a redirect that
/// disagrees with itself is an infinite loop and a white screen. It is pure
/// on purpose so it can be checked here rather than on a device.
void main() {
  const client = AppUser(
    id: 'u1',
    email: 'client@example.com',
    fullName: 'Thabo Mokoena',
  );
  const stylist = AppUser(
    id: 'u2',
    email: 'oscar@example.com',
    fullName: 'Oscar Poco',
    role: UserRole.stylist,
  );
  const owner = AppUser(
    id: 'u3',
    email: 'jabulile@example.com',
    fullName: 'Jabulile Mashibini',
    role: UserRole.owner,
  );

  const loading = AsyncValue<AppUser?>.loading();
  const noSession = AsyncValue<AppUser?>.data(null);
  const asClient = AsyncValue<AppUser?>.data(client);
  const asStylist = AsyncValue<AppUser?>.data(stylist);
  const asOwner = AsyncValue<AppUser?>.data(owner);

  group('while the stored session is being read', () {
    test('holds on the splash', () {
      expect(routeFor(loading, AppRoutes.splash), isNull);
    });

    test('sends anywhere else back to the splash', () {
      expect(routeFor(loading, AppRoutes.home), AppRoutes.splash);
      expect(routeFor(loading, AppRoutes.login), AppRoutes.splash);
    });
  });

  group('signing in is not the same as restoring a session', () {
    // Regression: signing in used to set a bare AsyncLoading, which the
    // redirect could not tell apart from the launch-time session restore. It
    // bounced the app to the splash and back, rebuilding the login screen
    // and wiping the form — typed email, password and error message gone.
    //
    // The fix is on both sides: the controller no longer discards the
    // previous value, so an in-flight sign-in still reads as data(null) and
    // stays put; and the redirect only forces the splash when loading has no
    // value at all.
    test('an in-flight sign-in stays on the login screen', () {
      expect(routeFor(noSession, AppRoutes.login), isNull);
    });

    test('only a valueless load forces the splash', () {
      expect(loading.hasValue, isFalse, reason: 'precondition');
      expect(routeFor(loading, AppRoutes.login), AppRoutes.splash);
      expect(routeFor(noSession, AppRoutes.login), isNull);
    });

    test('a failed sign-in leaves you on the login screen', () {
      final failed = AsyncValue<AppUser?>.error(
        Exception('bad credentials'),
        StackTrace.empty,
      );
      expect(routeFor(failed, AppRoutes.login), isNull);
    });
  });

  group('with no session', () {
    test('lands on login and stays there', () {
      expect(routeFor(noSession, AppRoutes.login), isNull);
    });

    test('bounces every other route to login', () {
      expect(routeFor(noSession, AppRoutes.home), AppRoutes.login);
      expect(routeFor(noSession, AppRoutes.staffAgenda), AppRoutes.login);
      expect(routeFor(noSession, AppRoutes.splash), AppRoutes.login);
    });
  });

  group('signed in as a client', () {
    test('leaves the splash and the login screen for the booking shell', () {
      expect(routeFor(asClient, AppRoutes.splash), AppRoutes.home);
      expect(routeFor(asClient, AppRoutes.login), AppRoutes.home);
    });

    test('stays put on a client route', () {
      expect(routeFor(asClient, AppRoutes.home), isNull);
    });

    test('cannot wander into the staff half', () {
      expect(routeFor(asClient, AppRoutes.staffAgenda), AppRoutes.home);
      expect(routeFor(asClient, AppRoutes.staffSchedule), AppRoutes.home);
    });
  });

  group('signed in as staff', () {
    test('a stylist lands on the staff shell, not the booking shell', () {
      expect(routeFor(asStylist, AppRoutes.splash), AppRoutes.staffAgenda);
      expect(routeFor(asStylist, AppRoutes.login), AppRoutes.staffAgenda);
    });

    test('the owner is treated as staff too', () {
      expect(routeFor(asOwner, AppRoutes.splash), AppRoutes.staffAgenda);
    });

    test('stays put on a staff route', () {
      expect(routeFor(asStylist, AppRoutes.staffAgenda), isNull);
    });

    test('is pushed out of the client half', () {
      expect(routeFor(asStylist, AppRoutes.home), AppRoutes.staffAgenda);
    });
  });

  group('no redirect loops', () {
    const states = <String, AsyncValue<AppUser?>>{
      'loading': loading,
      'signed out': noSession,
      'client': asClient,
      'stylist': asStylist,
      'owner': asOwner,
    };
    const locations = [
      AppRoutes.splash,
      AppRoutes.login,
      AppRoutes.home,
      AppRoutes.staffAgenda,
    ];

    for (final entry in states.entries) {
      test('${entry.key}: every route settles in one hop', () {
        for (final start in locations) {
          final first = routeFor(entry.value, start);
          if (first == null) {
            continue;
          }
          // Wherever it sends us, that destination must be final —
          // otherwise the router ping-pongs forever.
          expect(
            routeFor(entry.value, first),
            isNull,
            reason: '$start -> $first did not settle for ${entry.key}',
          );
        }
      });
    }
  });
}
