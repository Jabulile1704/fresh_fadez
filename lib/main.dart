import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'routes/app_router.dart';
import 'utils/constants.dart';
import 'utils/theme.dart';

void main() {
  runApp(const ProviderScope(child: FreshFadezApp()));
}

class FreshFadezApp extends ConsumerWidget {
  const FreshFadezApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: appName,
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    debugShowCheckedModeBanner: false,
    routerConfig: ref.watch(routerProvider),
  );
}
