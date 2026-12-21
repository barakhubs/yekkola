import 'package:flutter_test/flutter_test.dart';
import 'package:yekkola/core/router/app_router.dart';
import 'package:yekkola/core/router/deep_links.dart';

void main() {
  group('appLocationFor', () {
    test('maps notification links (web paths) to app screens', () {
      expect(appLocationFor('/courses/algebre'), Routes.course('algebre'));
      expect(appLocationFor('/professors/marie'), Routes.professor('marie'));
      expect(appLocationFor('/learn/c1'), Routes.learn('c1'));
      expect(appLocationFor('/learn/c1/l1', type: 'question_answered'), Routes.lessonQuestions('l1'));
      expect(appLocationFor('/learn/c1/l1'), Routes.learn('c1'));
      expect(appLocationFor('/courses/algebre/gift'), Routes.course('algebre'));
      expect(appLocationFor('/my-courses'), Routes.home);
      expect(appLocationFor('/orders/o1'), Routes.order('o1'));
      expect(appLocationFor('/certificates/ABC-123'), Routes.certificates);
      expect(appLocationFor('/account'), Routes.account);
    });

    test('drops the language prefix and accepts website URLs on our host only', () {
      expect(
        appLocationFor('https://yekkola.com/en/courses/algebre', webHost: 'yekkola.com'),
        Routes.course('algebre'),
      );
      expect(appLocationFor('https://www.yekkola.com/courses/x', webHost: 'yekkola.com'), Routes.course('x'));
      expect(appLocationFor('https://evil.example/courses/x', webHost: 'yekkola.com'), isNull);
      expect(appLocationFor('http://yekkola.com/courses/x', webHost: 'yekkola.com'), isNull);
    });

    test('ignores what the app has no screen for', () {
      expect(appLocationFor('/studio/payouts'), isNull);
      expect(appLocationFor('/orders?only=stuck'), Routes.account);
      expect(appLocationFor('/something/else'), isNull);
      expect(appLocationFor('/courses/a%3Fb'), isNull);
      expect(appLocationFor('/orders/a%2F..'), isNull);
    });
  });

  group('webPathRedirect', () {
    test('turns web-only paths into app locations and leaves app paths alone', () {
      expect(webPathRedirect('/en/courses/x'), Routes.course('x'));
      expect(webPathRedirect('/learn/c1/l1'), Routes.learn('c1'));
      expect(webPathRedirect('/courses/x/gift'), Routes.course('x'));
      expect(webPathRedirect('/studio/courses/1'), Routes.explore);
      expect(webPathRedirect('/learn/c1/lessons/l1'), isNull);
      expect(webPathRedirect('/learn/c1'), isNull);
      expect(webPathRedirect('/courses/x'), isNull);
      expect(webPathRedirect('/account/certificates/9'), isNull);
    });
  });
}
