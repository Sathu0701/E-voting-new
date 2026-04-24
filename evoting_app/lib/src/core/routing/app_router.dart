import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';

import '../auth/user_role_providers.dart';
import '../auth/user_profile_providers.dart';
import '../config/backend_mode.dart';
import '../demo/demo_auth.dart';
import '../supabase/supabase_providers.dart';
import '../../features/auth/auth_providers.dart';
import '../../features/auth/ui/admin_login_page.dart';
import '../../features/auth/ui/auth_landing_page.dart';
import '../../features/auth/ui/auth_debug_panel_page.dart';
import '../../features/auth/ui/login_page.dart';
import '../../features/auth/ui/register_page.dart';
import '../../features/auth/ui/voter_login_page.dart';
import '../../features/auth/ui/voter_register_page.dart';
import '../../features/dashboard/ui/dashboard_page.dart';
import '../../features/voter/ui/voter_page.dart';
import '../../features/elections/ui/election_detail_page.dart';
import '../../features/elections/ui/elections_page.dart';
import '../../features/elections/ui/vote_confirm_page.dart';
import '../../features/results/ui/results_page.dart';
import '../../features/admin/ui/admin_dashboard.dart';
import '../../features/admin/ui/admin_election_page.dart';
import '../../features/admin/ui/admin_voters_page.dart';
import '../../features/admin/ui/admin_results_page.dart';
import '../../features/admin/ui/create_election_page.dart';
import '../../features/admin/ui/edit_election_page.dart';
import '../../features/admin/ui/manage_candidates_page.dart';

class GoRouterRefreshNotifier extends ChangeNotifier {
  GoRouterRefreshNotifier(Ref ref) {
    _subAuth = ref.listen<AsyncValue<User?>>(authStateChangesProvider, (
      previous,
      next,
    ) {
      final prevUid = previous?.valueOrNull?.id;
      final nextUid = next.valueOrNull?.id;

      if (prevUid != nextUid) {
        ref.invalidate(userRoleStreamProvider);
        ref.invalidate(userVerifiedStreamProvider);
        ref.invalidate(userProfileStreamProvider);
      }

      notifyListeners();
    });
    _subRoleAccess = ref.listen<UserRoleAccessState>(
      userRoleAccessStateProvider,
      (previous, next) => notifyListeners(),
    );
  }

  late final ProviderSubscription<AsyncValue<User?>> _subAuth;
  late final ProviderSubscription<UserRoleAccessState> _subRoleAccess;

  @override
  void dispose() {
    _subAuth.close();
    _subRoleAccess.close();
    super.dispose();
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/auth',
    refreshListenable: GoRouterRefreshNotifier(ref),
    redirect: (context, state) {
      const publicEntry = '/auth';
      const roleLoadingPath = '/auth/role-loading';
      const roleErrorPath = '/auth/role-error';
      
      final signedIn = kDemoMode
          ? (ref.read(demoAuthUserProvider) != null)
          : (ref.read(supabaseAuthProvider).currentUser != null);

      final isOnAuth = state.matchedLocation.startsWith('/auth') || 
                       state.matchedLocation == '/admin-login' || 
                       state.matchedLocation == '/voter-login' || 
                       state.matchedLocation == '/voter-register' ||
                       state.matchedLocation == '/login' ||
                       state.matchedLocation == '/register';

      final isOnAdmin = state.matchedLocation.startsWith('/admin');
      final isInVoterArea = state.matchedLocation == '/home' ||
                            state.matchedLocation == '/voter' ||
                            state.matchedLocation.startsWith('/elections');

      if (!signedIn) {
        return isOnAuth ? null : publicEntry;
      }

      final access = ref.read(userRoleAccessStateProvider);
      if (access.status == UserRoleAccessStatus.loading) {
        return (state.matchedLocation == roleLoadingPath) ? null : roleLoadingPath;
      }

      if (access.status == UserRoleAccessStatus.error) {
        return (state.matchedLocation == roleErrorPath) ? null : roleErrorPath;
      }

      if (access.status == UserRoleAccessStatus.admin) {
        if (isOnAuth || state.matchedLocation == '/') return '/admin';
        if (isInVoterArea && !state.matchedLocation.contains('/results')) return '/admin';
      } else if (access.status == UserRoleAccessStatus.voter) {
        // Allow voters to access /voter-register to complete/fix their profile
        if (state.matchedLocation == '/voter-register') return null;
        
        if (isOnAuth || state.matchedLocation == '/') return '/home';
        if (isOnAdmin) return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(path: '/auth', builder: (context, _) => const AuthLandingPage()),
      GoRoute(path: '/auth/debug', builder: (context, _) => const AuthDebugPanelPage()),
      GoRoute(path: '/auth/role-loading', builder: (context, _) => const _RoleLoadingPage()),
      GoRoute(path: '/auth/role-error', builder: (context, _) => const _RoleErrorPage()),
      GoRoute(path: '/admin-login', builder: (context, _) => const AdminLoginPage()),
      GoRoute(path: '/voter-login', builder: (context, _) => const VoterLoginPage()),
      GoRoute(path: '/voter-register', builder: (context, _) => const VoterRegisterPage()),
      GoRoute(path: '/login', builder: (context, _) => const LoginPage()),
      GoRoute(path: '/register', builder: (context, _) => const RegisterPage()),
      GoRoute(path: '/', builder: (context, _) => const DashboardPage()),
      GoRoute(path: '/home', builder: (context, _) => const VoterPage()),
      GoRoute(path: '/voter', builder: (context, _) => const VoterPage()),
      GoRoute(path: '/elections', builder: (context, _) => const ElectionsPage()),
      GoRoute(
        path: '/elections/:electionId',
        builder: (context, state) => ElectionDetailPage(electionId: state.pathParameters['electionId']!),
      ),
      GoRoute(
        path: '/elections/:electionId/vote/:candidateId',
        builder: (context, state) => VoteConfirmPage(
          electionId: state.pathParameters['electionId']!,
          candidateId: state.pathParameters['candidateId']!,
        ),
      ),
      GoRoute(
        path: '/elections/:electionId/results',
        builder: (context, state) => ResultsPage(electionId: state.pathParameters['electionId']!),
      ),
      GoRoute(path: '/admin', builder: (context, _) => const AdminDashboardPage()),
      GoRoute(
        path: '/admin/elections/:electionId',
        builder: (context, state) => AdminElectionPage(electionId: state.pathParameters['electionId']!),
      ),
      GoRoute(path: '/admin/voters', builder: (context, _) => const AdminVotersPage()),
      GoRoute(path: '/admin/results', builder: (context, _) => const AdminResultsPage()),
      GoRoute(path: '/admin/create-election', builder: (context, _) => const CreateElectionPage()),
      GoRoute(
        path: '/admin/elections/:electionId/edit',
        builder: (context, state) => EditElectionPage(electionId: state.pathParameters['electionId']!),
      ),
      GoRoute(
        path: '/admin/elections/:electionId/candidates',
        builder: (context, state) => ManageCandidatesPage(electionId: state.pathParameters['electionId']!),
      ),
    ],
  );
});

class _RoleLoadingPage extends StatelessWidget {
  const _RoleLoadingPage();
  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Syncing with Supabase...'),
          ],
        ),
      ),
    );
  }
}

class _RoleErrorPage extends ConsumerWidget {
  const _RoleErrorPage();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(userRoleAccessStateProvider);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(state.message ?? 'Role loading failed.'),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => context.go('/auth'), child: const Text('Back')),
          ],
        ),
      ),
    );
  }
}
