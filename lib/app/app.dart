import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/game/game_screen.dart';
import '../features/home/home_screen.dart';
import '../features/map/map_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/session/session_screen.dart';
import '../features/skill/skill_screen.dart';
import 'providers.dart';
import 'theme.dart';

final _router = GoRouter(
  routes: [
    ShellRoute(
      builder: (context, state, child) => _Shell(location: state.uri.path, child: child),
      routes: [
        GoRoute(path: '/', pageBuilder: (c, s) => const NoTransitionPage(child: HomeScreen())),
        GoRoute(path: '/map', pageBuilder: (c, s) => const NoTransitionPage(child: MapScreen())),
        GoRoute(path: '/game', pageBuilder: (c, s) => const NoTransitionPage(child: GameScreen())),
        GoRoute(path: '/profile', pageBuilder: (c, s) => const NoTransitionPage(child: ProfileScreen())),
      ],
    ),
    GoRoute(path: '/skill/:id', builder: (c, s) => SkillScreen(skillId: s.pathParameters['id']!)),
    GoRoute(
      path: '/play/:kind',
      builder: (c, s) => SessionScreen(
        kind: s.pathParameters['kind']!,
        skillIds: (s.uri.queryParameters['skills'] ?? '').split(',').where((e) => e.isNotEmpty).toList(),
        level: int.tryParse(s.uri.queryParameters['level'] ?? ''),
        mcq: s.uri.queryParameters['mcq'] != '0',
      ),
    ),
  ],
);

class MathMeApp extends ConsumerWidget {
  const MathMeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep home sync running for the life of the app (no rebuilds).
    ref.listen(syncProvider, (_, _) {});
    return MaterialApp.router(
      title: 'MathMe',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      routerConfig: _router,
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.location, required this.child});
  final String location;
  final Widget child;

  static const _tabs = ['/', '/map', '/game', '/profile'];

  @override
  Widget build(BuildContext context) {
    final index = _tabs.indexOf(location).clamp(0, 3);
    return Scaffold(
      body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: child))),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => context.go(_tabs[i]),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.wb_sunny_outlined), selectedIcon: Icon(Icons.wb_sunny), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Map'),
          NavigationDestination(icon: Icon(Icons.bolt_outlined), selectedIcon: Icon(Icons.bolt), label: 'Game'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Me'),
        ],
      ),
    );
  }
}
