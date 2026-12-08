// SDK library. It is not published on pub.dev.
// ignore: depend_on_referenced_packages
import 'package:flutter_web_plugins/url_strategy.dart';

/// Email links use `/invite?token=`, not `/#/invite`. Path URLs make that
/// route visible to go_router. The auth `code` or `#access_token` stays beside
/// the invitation token instead of replacing the route.
void configureUrlStrategy() {
  usePathUrlStrategy();
}
