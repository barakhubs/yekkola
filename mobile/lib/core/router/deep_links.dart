import 'app_router.dart';

/// The app screen for a link the API or the website gives (PRD-10 FR-03/FR-04): a notification's `link` is a
/// web path (`/courses/algebre`, `/learn/{course}/{lesson}`…), and App Links bring whole URLs
/// (`https://yekkola.com/en/courses/algebre`). Null: nothing in the app matches (professor studio, staff pages,
/// another site), and the caller stays where it is. Pure, so every mapping is easy to check.
String? appLocationFor(String link, {String? webHost}) {
  final uri = Uri.tryParse(link.trim());
  if (uri == null) return null;
  if (uri.hasScheme) {
    if (uri.scheme != 'https' || (webHost != null && uri.host != webHost && uri.host != 'www.$webHost')) return null;
  }

  var segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  // The website's language prefix (French has none).
  if (segments.isNotEmpty && segments.first == 'en') segments = segments.sublist(1);
  if (segments.isEmpty) return Routes.explore;

  final [first, ...rest] = segments;
  return switch ((first, rest)) {
    ('courses', [final slug]) => Routes.course(slug),
    ('professors', [final slug]) => Routes.professor(slug),
    ('learn', [final course]) => Routes.learn(course),
    // Lesson links come with answers and replies: open the lesson's questions.
    ('learn', [_, final lesson]) => Routes.lessonQuestions(lesson),
    ('my-courses', []) => Routes.home,
    ('orders', [final order]) => Routes.order(order),
    ('certificates', _) => Routes.certificates,
    ('account', _) || ('orders', []) => Routes.account,
    _ => null,
  };
}

/// Web-only paths that reach the router from App Links (Android hands over the URL's path): the language prefix,
/// `/learn/{course}/{lesson}`, `/my-courses`… go to their app screen; paths the app also has (`/courses/{slug}`)
/// and app-only paths are left alone (null).
String? webPathRedirect(String path) {
  final segments = Uri.parse(path).pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) return null;
  final webOnly = switch (segments) {
    ['en', ...] || ['my-courses'] || ['orders'] || ['certificates', ...] => true,
    ['learn', _, final second] => second != 'lessons' && second != 'documents' && second != 'quizzes',
    ['studio', ...] => true,
    _ => false,
  };
  if (!webOnly) return null;
  return appLocationFor(path) ?? Routes.explore;
}
