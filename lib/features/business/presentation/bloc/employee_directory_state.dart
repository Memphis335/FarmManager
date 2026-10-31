part of 'employee_directory_cubit.dart';

enum EmployeeDirectoryStatus { initial, loading, ready, failure }

class EmployeeDirectoryState extends Equatable {
  const EmployeeDirectoryState({
    required this.status,
    this.members = const [],
    this.error,
  });

  const EmployeeDirectoryState.initial()
      : this(status: EmployeeDirectoryStatus.initial);

  factory EmployeeDirectoryState.ready(List<EmployeeMember> members) {
    return EmployeeDirectoryState(
      status: EmployeeDirectoryStatus.ready,
      members: members,
    );
  }

  factory EmployeeDirectoryState.failure(String error) {
    return EmployeeDirectoryState(
      status: EmployeeDirectoryStatus.failure,
      error: error,
    );
  }

  final EmployeeDirectoryStatus status;
  final List<EmployeeMember> members;
  final String? error;

  EmployeeDirectoryState copyWith({
    EmployeeDirectoryStatus? status,
    List<EmployeeMember>? members,
    String? error,
  }) {
    return EmployeeDirectoryState(
      status: status ?? this.status,
      members: members ?? this.members,
      error: error,
    );
  }

  @override
  List<Object?> get props => [status, members, error];
}
