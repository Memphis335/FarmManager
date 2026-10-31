part of 'session_cubit.dart';

enum SessionStatus { initial, loading, authenticated, unauthenticated, failure }

class SessionState extends Equatable {
  const SessionState({
    required this.status,
    this.profile,
    this.businesses = const [],
    this.selectedBusiness,
    this.errorMessage,
  });

  const SessionState.initial()
      : this(status: SessionStatus.initial);

  const SessionState.unauthenticated()
      : this(status: SessionStatus.unauthenticated);

  factory SessionState.authenticated({
    UserProfile? profile,
    required List<BusinessModel> businesses,
    BusinessModel? selectedBusiness,
  }) {
    return SessionState(
      status: SessionStatus.authenticated,
      profile: profile,
      businesses: businesses,
      selectedBusiness: selectedBusiness,
    );
  }

  factory SessionState.failure(String message) {
    return SessionState(status: SessionStatus.failure, errorMessage: message);
  }

  final SessionStatus status;
  final UserProfile? profile;
  final List<BusinessModel> businesses;
  final BusinessModel? selectedBusiness;
  final String? errorMessage;

  bool get isManager => selectedBusiness?.isManager ?? false;

  SessionState copyWith({
    SessionStatus? status,
    UserProfile? profile,
    List<BusinessModel>? businesses,
    BusinessModel? selectedBusiness,
    String? errorMessage,
  }) {
    return SessionState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      businesses: businesses ?? this.businesses,
      selectedBusiness: selectedBusiness ?? this.selectedBusiness,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props =>
      [status, profile, businesses, selectedBusiness, errorMessage];
}
