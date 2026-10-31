import 'package:farm_manager/features/auth/presentation/bloc/login_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('LoginState defaults to email method', () {
    const state = LoginState();
    expect(state.method, LoginMethod.email);
    expect(state.status, LoginStatus.idle);
  });
}
