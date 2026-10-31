import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/employee_member.dart';
import '../../domain/business_service.dart';

part 'employee_directory_state.dart';

class EmployeeDirectoryCubit extends Cubit<EmployeeDirectoryState> {
  EmployeeDirectoryCubit(this._businessService)
      : super(const EmployeeDirectoryState.initial());

  final BusinessService _businessService;

  Future<void> load(String businessId) async {
    emit(state.copyWith(status: EmployeeDirectoryStatus.loading));
    try {
      final members = await _businessService.listEmployees(businessId);
      emit(EmployeeDirectoryState.ready(members));
    } catch (e) {
      emit(EmployeeDirectoryState.failure(e.toString()));
    }
  }
}
