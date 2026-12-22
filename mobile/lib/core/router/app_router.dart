import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/account/presentation/account_screen.dart';
import '../../features/account/presentation/devices_screen.dart';
import '../../features/auth/domain/auth_state.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/code_screen.dart';
import '../../features/auth/presentation/device_limit_screen.dart';
import '../../features/auth/presentation/phone_screen.dart';
import '../../features/auth/presentation/profile_screen.dart';
import '../../features/auth/presentation/suspended_screen.dart';
import '../../features/catalog/data/catalog_repository.dart';
import '../../features/catalog/presentation/course_screen.dart';
import '../../features/catalog/presentation/explore_screen.dart';
import '../../features/catalog/presentation/professor_screen.dart';
import '../../features/catalog/presentation/search_screen.dart';
import '../../features/community/presentation/qa_screens.dart';
import '../../features/checkout/presentation/checkout_screen.dart';
import '../../features/checkout/presentation/order_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/learning/presentation/certificates_screen.dart';
import '../../features/learning/presentation/document_screen.dart';
import '../../features/learning/presentation/learn_course_screen.dart';
import '../../features/learning/presentation/lesson_player_screen.dart';
import '../../features/learning/presentation/my_courses_screen.dart';
import '../../features/learning/presentation/quiz_screen.dart';
import '../../features/media/presentation/downloads_screen.dart';
import '../../features/media/presentation/offline_player_screen.dart';
import '../../features/onboarding/presentation/onboarding_controller.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../api/generated/yekkola_api.dart';
import 'deep_links.dart';

abstract final class Routes {
  static const signIn = '/sign-in';
  static const signInCode = '/sign-in/code';
  static const signInDevices = '/sign-in/devices';
  static const welcome = '/welcome';
  static const suspended = '/suspended';

  /// Welcome pages, once per install.
  static const onboarding = '/onboarding';

  /// Landing after sign-in: discovery.
  static const explore = '/explore';
  static const search = '/explore/search';

  /// The search tab (browse categories, then search).
  static const searchTab = '/search';
  static String course(String slug) => '/courses/$slug';
  static String professor(String slug) => '/professors/$slug';
  static String checkout(String courseId) => '/checkout/$courseId';
  static String order(String orderId) => '/orders/$orderId';
  static String learn(String courseId) => '/learn/$courseId';
  static String lesson(String courseId, String lessonUid) => '/learn/$courseId/lessons/$lessonUid';
  static String document(String courseId, String lessonUid) => '/learn/$courseId/documents/$lessonUid';
  static String quiz(String courseId, String lessonUid) => '/learn/$courseId/quizzes/$lessonUid';

  /// My courses.
  static const home = '/home';
  static const account = '/account';
  static const devices = '/account/devices';
  static const certificates = '/account/certificates';
  static String certificate(String id) => '/account/certificates/$id';
  static String lessonQuestions(String lessonUid) => '/lessons/$lessonUid/questions';
  static String thread(String threadId) => '/threads/$threadId';
  static const downloads = '/downloads';
  static String offlinePlayer(String lessonUid) => '/downloads/$lessonUid';
}

/// Pages anyone may open, signed in or not: browsing the catalogue needs no account.
bool isPublicLocation(String path) =>
    path == Routes.explore ||
    path == Routes.search ||
    path == Routes.searchTab ||
    path.startsWith('/courses/') ||
    path.startsWith('/professors/');

/// The sign-in screen, remembering where to come back to.
String signInFrom(String location) => Uri(path: Routes.signIn, queryParameters: {'from': location}).toString();

/// Where to go after signing in: an app location from `?from=` (never another site), else the landing tab.
String? safeReturn(String? from) =>
    from != null && from.startsWith('/') && !from.startsWith('//') && !from.startsWith(Routes.signIn) ? from : null;

/// A new install sees the welcome pages first, then goes on to where it was opened for.
String? onboardingRedirect({required bool done, required String location}) {
  if (done || Uri.parse(location).path == Routes.onboarding) return null;
  return Uri(path: Routes.onboarding, queryParameters: {'from': location}).toString();
}

/// Where the session says the user must be, or null to stay. Pure, so it is easy to reason about.
/// [location] is the full location (path and query); [returnTo] is where a guest was when asked to sign in.
String? authRedirect(AuthState auth, String location, {String? returnTo}) {
  final path = Uri.parse(location).path;
  final inSignIn = path.startsWith(Routes.signIn);

  return switch (auth) {
    // Guests browse freely; anything else asks them to sign in first, then comes back.
    SignedOut() => inSignIn || isPublicLocation(path) ? null : signInFrom(location),
    SignedIn(:final user) when user.isSuspended => path == Routes.suspended ? null : Routes.suspended,
    SignedIn(:final user) when user.needsProfile => path == Routes.welcome ? null : Routes.welcome,
    SignedIn() => inSignIn || path == Routes.welcome || path == Routes.suspended ? (returnTo ?? Routes.explore) : null,
  };
}

final _rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<AuthState>(ref.read(authControllerProvider));
  ref.listen(authControllerProvider, (_, next) => refresh.value = next);
  ref.onDispose(refresh.dispose);

  // Where a guest was when asked to sign in (also across the code and name steps).
  String? returnTo;

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.explore,
    refreshListenable: refresh,
    // Website links (App Links) first become app locations, then the session decides.
    redirect: (context, state) {
      final web = webPathRedirect(state.uri.path);
      if (web != null) return web;
      final welcome = onboardingRedirect(done: ref.read(onboardingControllerProvider), location: state.uri.toString());
      if (welcome != null) return welcome;
      if (state.uri.path == Routes.onboarding) return null;
      // Opening the sign-in screen sets (or clears) where to come back to.
      if (state.uri.path == Routes.signIn) returnTo = safeReturn(state.uri.queryParameters['from']);
      final target = authRedirect(refresh.value, state.uri.toString(), returnTo: returnTo);
      if (refresh.value is SignedIn && target == returnTo) returnTo = null;
      return target;
    },
    // A link to a page the app doesn't have: the landing tab rather than an error page.
    onException: (_, _, router) => router.go(Routes.explore),
    routes: [
      GoRoute(
        path: Routes.onboarding,
        builder: (_, state) => OnboardingScreen(from: state.uri.queryParameters['from']),
      ),
      GoRoute(path: Routes.signIn, builder: (_, _) => const PhoneScreen()),
      GoRoute(path: Routes.signInCode, builder: (_, _) => const CodeScreen()),
      GoRoute(path: Routes.signInDevices, builder: (_, _) => const DeviceLimitScreen()),
      GoRoute(path: Routes.welcome, builder: (_, _) => const ProfileScreen()),
      GoRoute(path: Routes.suspended, builder: (_, _) => const SuspendedScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            TabsShell(selectedIndex: shell.currentIndex, onSelect: shell.goBranch, child: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.explore, builder: (_, _) => const ExploreScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.searchTab, builder: (_, _) => const SearchScreen(isTab: true))],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.home, builder: (_, _) => const MyCoursesScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.downloads,
                builder: (_, _) => const DownloadsScreen(),
                routes: [
                  GoRoute(
                    path: ':lesson',
                    // Full screen, above the tabs.
                    parentNavigatorKey: _rootKey,
                    builder: (_, state) =>
                        OfflinePlayerScreen(lessonUid: state.pathParameters['lesson']!, title: state.extra as String?),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.account, builder: (_, _) => const AccountScreen())],
          ),
        ],
      ),
      GoRoute(
        path: Routes.search,
        builder: (_, state) =>
            SearchScreen(initial: state.extra is CourseQuery ? state.extra! as CourseQuery : const CourseQuery()),
      ),
      GoRoute(
        path: '/courses/:slug',
        builder: (_, state) => CourseScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/professors/:slug',
        builder: (_, state) => ProfessorScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/checkout/:course',
        builder: (_, state) => CheckoutScreen(courseId: state.pathParameters['course']!),
      ),
      GoRoute(
        path: '/orders/:order',
        builder: (_, state) => OrderScreen(orderId: state.pathParameters['order']!),
      ),
      GoRoute(
        path: '/learn/:course',
        builder: (_, state) => LearnCourseScreen(courseId: state.pathParameters['course']!),
        routes: [
          GoRoute(
            path: 'lessons/:lesson',
            builder: (_, state) => LessonPlayerScreen(
              lessonUid: state.pathParameters['lesson']!,
              args: state.extra is LessonArgs ? state.extra! as LessonArgs : const LessonArgs(),
            ),
          ),
          GoRoute(
            path: 'documents/:lesson',
            builder: (_, state) {
              final args = state.extra is DocumentArgs ? state.extra! as DocumentArgs : const DocumentArgs();
              return DocumentScreen(
                lessonUid: state.pathParameters['lesson']!,
                title: args.title,
                completed: args.completed,
              );
            },
          ),
          GoRoute(
            path: 'quizzes/:lesson',
            builder: (_, state) => QuizScreen(
              courseId: state.pathParameters['course']!,
              lessonUid: state.pathParameters['lesson']!,
              args: state.extra is QuizArgs ? state.extra! as QuizArgs : const QuizArgs(),
            ),
          ),
        ],
      ),
      GoRoute(path: Routes.devices, builder: (_, _) => const DevicesScreen()),
      GoRoute(
        path: Routes.certificates,
        builder: (_, _) => const CertificatesScreen(),
        routes: [
          GoRoute(
            path: ':certificate',
            builder: (_, state) => CertificateScreen(
              certificateId: state.pathParameters['certificate']!,
              initial: state.extra is CertificateResource ? state.extra! as CertificateResource : null,
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/lessons/:lesson/questions',
        builder: (_, state) => LessonQuestionsScreen(
          lessonUid: state.pathParameters['lesson']!,
          lessonTitle: state.extra is String ? state.extra! as String : null,
        ),
      ),
      GoRoute(
        path: '/threads/:thread',
        builder: (_, state) => ThreadScreen(threadId: state.pathParameters['thread']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
