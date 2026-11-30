import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../features/catalog/catalog_forms.dart';
import '../features/operations/forms.dart';
import '../features/screens/screens.dart';

String _homeFor(UserRole role) =>
    role == UserRole.capturista ? '/capture' : '/home';

CustomTransitionPage<void> _tabPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 140),
    reverseTransitionDuration: const Duration(milliseconds: 100),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: FadeTransition(opacity: curve, child: child),
      );
    },
  );
}

GoRouter createAppRouter(AppStore store) => GoRouter(
  initialLocation: '/splash',
  refreshListenable: store,
  redirect: (context, state) {
    final path = state.uri.path;
    final isPublicRoute =
        path == '/splash' ||
        path == '/login' ||
        path == '/company/new' ||
        path == '/recuperar-contrasena' ||
        path == '/verificar-codigo-contrasena' ||
        path == '/restablecer-contrasena';

    if (!store.isAuthenticated) {
      return isPublicRoute ? null : '/login';
    }
    if (path == '/recuperar-contrasena' ||
        path == '/verificar-codigo-contrasena' ||
        path == '/restablecer-contrasena') {
      return null;
    }
    if (isPublicRoute) return _homeFor(store.role);

    final role = store.role;
    if ((path == '/home' || path == '/sales' || path.startsWith('/sales/')) &&
        role == UserRole.capturista) {
      return '/capture';
    }
    if (path == '/capture' && role == UserRole.contador) return '/home';
    if (path == '/records' && role == UserRole.contador) return '/home';
    if ((path == '/properties' ||
            path == '/receivables' ||
            path == '/clients' ||
            path == '/suppliers' ||
            path == '/expense-categories' ||
            path == '/users' ||
            path == '/company' ||
            path == '/audit' ||
            path == '/alerts' ||
            path == '/comparison' ||
            path == '/reports' ||
            path == '/profile' ||
            path == '/help') &&
        !store.canAccess(_moduleSlugForPath[path]!)) {
      return _homeFor(role);
    }
    if (path.startsWith('/module/')) {
      final slug = path.substring('/module/'.length);
      if (!store.canAccess(slug)) return _homeFor(role);
    }
    if (path.startsWith('/catalog-form/') && role != UserRole.admin) {
      return _homeFor(role);
    }
    if (path.startsWith('/form/')) {
      final type = path.substring('/form/'.length);
      final allowed = switch (role) {
        UserRole.admin => true,
        UserRole.capturista => const {
          'activity',
          'expense',
          'harvest',
          'loss',
        }.contains(type),
        UserRole.contador => const {'sale', 'payment'}.contains(type),
      };
      if (!allowed) return _homeFor(role);
    }
    return null;
  },
  routes: [
    GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
    GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
    GoRoute(
      path: '/recuperar-contrasena',
      builder: (_, state) {
        final queryEmail = state.uri.queryParameters['correo'];
        final extraEmail = state.extra is String ? state.extra as String : '';
        return ForgotPasswordScreen(initialEmail: queryEmail ?? extraEmail);
      },
    ),
    GoRoute(
      path: '/verificar-codigo-contrasena',
      builder: (_, state) {
        final queryEmail = state.uri.queryParameters['correo'];
        final extraEmail = state.extra is String ? state.extra as String : '';
        return VerifyRecoveryOtpScreen(email: queryEmail ?? extraEmail);
      },
    ),
    GoRoute(
      path: '/restablecer-contrasena',
      builder: (_, state) {
        final extra =
            state.extra is Map ? state.extra as Map : const <String, dynamic>{};
        return RecoveryPasswordScreen(
          email: '${extra['email'] ?? ''}',
          resetToken: '${extra['resetToken'] ?? ''}',
        );
      },
    ),
    GoRoute(
      path: '/company/new',
      builder: (_, __) => const CompanyFormScreen(),
    ),
    ShellRoute(
      builder:
          (_, state, child) =>
              MainTabShell(currentPath: state.uri.path, child: child),
      routes: [
        GoRoute(
          path: '/home',
          pageBuilder: (_, state) => _tabPage(state, const HomeScreen()),
        ),
        GoRoute(
          path: '/capture',
          pageBuilder:
              (_, state) => _tabPage(state, const CaptureHomeScreen()),
        ),
        GoRoute(
          path: '/cycles',
          pageBuilder: (_, state) => _tabPage(state, const CyclesScreen()),
        ),
        GoRoute(
          path: '/sales',
          pageBuilder: (_, state) => _tabPage(state, const SalesScreen()),
        ),
        GoRoute(
          path: '/records',
          pageBuilder: (_, state) => _tabPage(state, const RecordsScreen()),
        ),
        GoRoute(
          path: '/more',
          pageBuilder: (_, state) => _tabPage(state, const MoreScreen()),
        ),
      ],
    ),
    GoRoute(
      path: '/cycles/:id',
      builder: (_, state) => CycleDetailScreen(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/sales/:id',
      builder: (_, state) => SaleDetailScreen(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/properties',
      builder: (_, __) => const ModuleScreen(slug: 'predios'),
    ),
    GoRoute(
      path: '/receivables',
      builder: (_, __) => const ModuleScreen(slug: 'cuentas-por-cobrar'),
    ),
    GoRoute(
      path: '/clients',
      builder: (_, __) => const ModuleScreen(slug: 'clientes'),
    ),
    GoRoute(
      path: '/suppliers',
      builder: (_, __) => const ModuleScreen(slug: 'proveedores'),
    ),
    GoRoute(
      path: '/crops',
      builder: (_, __) => const ModuleScreen(slug: 'cultivos'),
    ),
    GoRoute(
      path: '/expense-categories',
      builder: (_, __) => const ModuleScreen(slug: 'categorias'),
    ),
    GoRoute(
      path: '/users',
      builder: (_, __) => const ModuleScreen(slug: 'usuarios'),
    ),
    GoRoute(
      path: '/company',
      builder: (_, __) => const ModuleScreen(slug: 'empresa'),
    ),
    GoRoute(
      path: '/audit',
      builder: (_, __) => const ModuleScreen(slug: 'auditoria'),
    ),
    GoRoute(
      path: '/alerts',
      builder: (_, __) => const ModuleScreen(slug: 'alertas'),
    ),
    GoRoute(
      path: '/comparison',
      builder: (_, __) => const ModuleScreen(slug: 'comparativo'),
    ),
    GoRoute(
      path: '/reports',
      builder: (_, __) => const ModuleScreen(slug: 'reportes'),
    ),
    GoRoute(
      path: '/profile',
      builder: (_, __) => const ModuleScreen(slug: 'perfil'),
    ),
    GoRoute(
      path: '/help',
      builder: (_, __) => const ModuleScreen(slug: 'ayuda'),
    ),
    GoRoute(
      path: '/catalog-form/:type',
      builder: (_, state) => CatalogFormScreen(
        type: state.pathParameters['type']!,
        recordId: state.uri.queryParameters['id'],
      ),
    ),
    GoRoute(
      path: '/module/:slug',
      builder: (_, state) => ModuleScreen(slug: state.pathParameters['slug']!),
    ),
    GoRoute(
      path: '/form/:type',
      builder:
          (_, state) => DataFormScreen(
            type: state.pathParameters['type']!,
            cycleId: state.uri.queryParameters['cycle'],
            saleId: state.uri.queryParameters['sale'],
          ),
    ),
  ],
  errorBuilder:
      (_, __) =>
          const Scaffold(body: Center(child: Text('Pantalla no encontrada'))),
);

const _moduleSlugForPath = {
  '/properties': 'predios',
  '/crops': 'cultivos',
  '/receivables': 'cuentas-por-cobrar',
  '/clients': 'clientes',
  '/suppliers': 'proveedores',
  '/expense-categories': 'categorias',
  '/users': 'usuarios',
  '/company': 'empresa',
  '/audit': 'auditoria',
  '/alerts': 'alertas',
  '/comparison': 'comparativo',
  '/reports': 'reportes',
  '/profile': 'perfil',
  '/help': 'ayuda',
};
