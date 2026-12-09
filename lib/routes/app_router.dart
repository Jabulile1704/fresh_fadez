import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/app_user.dart';
import '../providers/app_providers.dart';
import '../screens/forgot_password_screen.dart';
import '../screens/login_screen.dart';
import '../screens/reset_password_screen.dart';
import '../screens/sign_up_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/staff_home_screen.dart';
import '../widgets/app_shell.dart';
import 'app_routes.dart';

/// Routing, with who is signed in deciding where you land.
///
/// `User.role` existed from the start and was never read. It is read here:
/// a client gets the booking shell, a stylist or the owner gets the staff
/// shell, and nobody gets either until the stored session has been checked.
///
/// The router is built once and refreshed through a [ValueNotifier] rather
/// than rebuilt on every auth change — rebuilding a GoRouter throws away the
/// navigation stack, so a token refresh mid-booking would bounce the user to
/// the start of the flow.
final routerProvider = Provider<GoRouter>((ref) {
  final authState = ValueNotifier<AsyncValue<AppUser?>>(
    const AsyncValue.loading(),
  );

  ref
    ..listen(
      authControllerProvider,
      (_, next) => authState.value = next,
      fireImmediately: true,
    )
    ..onDispose(authState.dispose);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: kDebugMode,
    refreshListenable: authState,
    redirect: (context, state) =>
        _redirect(authState.value, state.matchedLocation),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) =>
            ResetPasswordScreen(token: state.extra as String?),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const AppShell(),
      ),
      GoRoute(
        path: AppRoutes.staffAgenda,
        builder: (context, state) => const StaffHomeScreen(),
      ),
    ],
  );
});

/// Where a visitor should be, given the session. Returning `null` means
/// "where you are is fine".
///
/// Kept pure and separate from the router so it can be unit-tested — a
/// redirect that loops is a white screen, and that is worth a test.
@visibleForTesting
String? routeFor(AsyncValue<AppUser?> auth, String location) =>
    _redirect(auth, location);

/// Routes a signed-out visitor is allowed to be on. Everything else sends
/// them to the login screen.
const Set<String> _publicRoutes = {
  AppRoutes.login,
  AppRoutes.signUp,
  AppRoutes.forgotPassword,
  AppRoutes.resetPassword,
};

String? _redirect(AsyncValue<AppUser?> auth, String location) {
  final isSplash = location == AppRoutes.splash;
  final isPublic = _publicRoutes.contains(location);

  // Still reading the stored session on launch: hold on the splash rather
  // than flashing the login screen at someone who is already signed in.
  //
  // `hasValue` is what separates that from a sign-in in progress. Both are
  // "loading", but only the launch case has no value yet. Without this
  // distinction, tapping Sign in bounces the app to the splash and back,
  // which rebuilds the login screen and wipes the form — fields, error and
  // all.
  if (auth.isLoading && !auth.hasValue) {
    return isSplash ? null : AppRoutes.splash;
  }

  final user = auth.value;

  if (user == null) {
    return isPublic ? null : AppRoutes.login;
  }

  final home = user.role.isStaff ? AppRoutes.staffAgenda : AppRoutes.home;

  // Signed in but sitting on the splash or one of the auth screens.
  if (isSplash || isPublic) {
    return home;
  }

  // Staff and clients cannot wander into each other's half of the app.
  final onStaffRoute = location.startsWith('/staff');
  if (user.role.isStaff != onStaffRoute) {
    return home;
  }

  return null;
}
