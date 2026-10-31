import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/data/auth_repository.dart';

/// Notifies [GoRouter] when Supabase auth session changes.
class AuthRefreshNotifier extends ChangeNotifier {
  AuthRefreshNotifier(AuthRepository repository) {
    _subscription = repository.authStateChanges.listen((_) {
      notifyListeners();
    });
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
