import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../ui/screens/account.dart';
import '../ui/screens/assistant.dart';
import '../ui/screens/claims.dart';
import '../ui/screens/finance.dart';
import '../ui/screens/home.dart';
import '../ui/screens/onboarding.dart';
import '../ui/screens/products.dart';
import '../ui/screens/scanner.dart';
import 'app_state.dart';

const _public = {'/welcome', '/auth'};

GoRouter buildRouter(AppState state) => GoRouter(
  initialLocation: '/home',
  refreshListenable: state,
  redirect: (context, st) {
    final loc = st.matchedLocation;
    if (!state.authResolved) return loc == '/splash' ? null : '/splash';
    final signedIn = state.user != null;
    if (!signedIn) return _public.contains(loc) ? null : '/welcome';
    if (!state.hasConsent) return loc == '/consent' ? null : '/consent';
    if (!state.onboardingDone) return loc == '/tutorial' ? null : '/tutorial';
    if (_public.contains(loc) ||
        loc == '/splash' ||
        loc == '/tutorial' ||
        loc == '/consent') {
      return '/home';
    }
    return null;
  },
  routes: [
    GoRoute(path: '/splash', builder: (_, _) => const _Splash()),
    GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
    GoRoute(
      path: '/auth',
      builder: (_, s) =>
          AuthScreen(signup: s.uri.queryParameters['mode'] == 'signup'),
    ),
    GoRoute(path: '/consent', builder: (_, _) => const ConsentScreen()),
    GoRoute(path: '/tutorial', builder: (_, _) => const TutorialScreen()),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => ShellScaffold(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/products',
              builder: (_, _) => const ProductsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/scan', builder: (_, _) => const ScannerScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/assistant',
              builder: (_, _) => const AssistantScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/product/:id',
      builder: (_, s) => ProductDetailScreen(id: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/product-form',
      builder: (_, s) => ProductFormScreen(
        id: s.uri.queryParameters['id'],
        initial: s.extra as Product?,
      ),
    ),
    GoRoute(
      path: '/expiring',
      builder: (_, _) => const WarrantyListScreen(expired: false),
    ),
    GoRoute(
      path: '/expired',
      builder: (_, _) => const WarrantyListScreen(expired: true),
    ),
    GoRoute(
      path: '/notifications',
      builder: (_, _) => const NotificationsScreen(),
    ),
    GoRoute(path: '/claims', builder: (_, _) => const ClaimsScreen()),
    GoRoute(
      path: '/claims/new',
      builder: (_, s) =>
          NewClaimScreen(productId: s.uri.queryParameters['product']),
    ),
    GoRoute(
      path: '/claims/:id',
      builder: (_, s) => ClaimDetailScreen(id: s.pathParameters['id']!),
    ),
    GoRoute(path: '/plans', builder: (_, _) => const PlansScreen()),
    GoRoute(path: '/family', builder: (_, _) => const FamilyScreen()),
    GoRoute(path: '/finance', builder: (_, _) => const FinanceScreen()),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    GoRoute(path: '/help', builder: (_, _) => const HelpScreen()),
  ],
);

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
