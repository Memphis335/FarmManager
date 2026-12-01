import 'package:equatable/equatable.dart';

import '../../../../core/domain/domain_enums.dart';

class EmployeeMember extends Equatable {
  const EmployeeMember({
    required this.membershipId,
    required this.userId,
    required this.role,
    required this.status,
    this.deactivatedAt,
    this.fullName,
    this.avatarUrl,
    this.phone,
  });

  final String membershipId;
  final String userId;
  final MembershipRole role;
  final MembershipStatus status;
  final DateTime? deactivatedAt;
  final String? fullName;
  final String? avatarUrl;
  final String? phone;

  factory EmployeeMember.fromJson(Map<String, dynamic> json) {
    final profileRaw = json['users_profiles'];
    Map<String, dynamic>? profile;
    if (profileRaw is Map) {
      profile = Map<String, dynamic>.from(profileRaw);
    }

    return EmployeeMember(
      membershipId: json['id'] as String,
      userId: json['user_id'] as String,
      role: MembershipRole.fromJson(json['role'] as String),
      status: json['deactivated_at'] != null
          ? MembershipStatus.deactivated
          : MembershipStatus.fromJson(json['status'] as String),
      deactivatedAt: json['deactivated_at'] != null
          ? DateTime.parse(json['deactivated_at'] as String)
          : null,
      fullName: profile?['full_name'] as String?,
      avatarUrl: profile?['avatar_url'] as String?,
      phone: profile?['phone'] as String?,
    );
  }

  @override
  List<Object?> get props =>
      [membershipId, userId, role, status, deactivatedAt, fullName, avatarUrl, phone];
}
