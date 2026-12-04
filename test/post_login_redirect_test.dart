import 'package:farm_manager/core/router/post_login_redirect.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tokenPath = '/invite?token=abc';

  test('invite token round-trips through the login query', () {
    final location = PostLoginRedirect.loginLocation(returnTo: tokenPath);
    final uri = Uri.parse(location);

    expect(uri.path, '/login');
    expect(PostLoginRedirect.location(uri), tokenPath);
  });

  test('unsafe redirects are dropped', () {
    expect(PostLoginRedirect.sanitize(null), isNull);
    expect(PostLoginRedirect.sanitize(''), isNull);
    expect(PostLoginRedirect.sanitize('https://evil.test/invite'), isNull);
    expect(PostLoginRedirect.sanitize('//evil.test'), isNull);
    expect(PostLoginRedirect.sanitize('/invite/../../etc'), isNull);
    expect(PostLoginRedirect.sanitize('/not-a-route'), isNull);
    expect(
      PostLoginRedirect.loginLocation(returnTo: 'https://evil.test'),
      '/login',
    );
  });

  test('home, onboard, and task routes stay inside the app', () {
    expect(PostLoginRedirect.sanitize('/home'), '/home');
    expect(PostLoginRedirect.sanitize('/onboard'), '/onboard');
    expect(PostLoginRedirect.sanitize('/tasks/new'), '/tasks/new');
    expect(
      PostLoginRedirect.sanitize('/tasks/11111111-1111-1111-1111-111111111111'),
      '/tasks/11111111-1111-1111-1111-111111111111',
    );
    expect(PostLoginRedirect.sanitize('/tasks/not-a-task'), isNull);
  });
}
