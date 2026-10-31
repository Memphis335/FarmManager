import 'package:equatable/equatable.dart';

import '../../../../core/domain/domain_enums.dart';

class BusinessModel extends Equatable {
  const BusinessModel({
    required this.id,
    required this.name,
    required this.type,
    required this.membershipRole,
  });

  final String id;
  final String name;
  final BusinessType type;
  final MembershipRole membershipRole;

  bool get isManager =>
      membershipRole == MembershipRole.owner ||
      membershipRole == MembershipRole.manager;

  factory BusinessModel.fromMembershipRow(Map<String, dynamic> json) {
    final business = Map<String, dynamic>.from(json['businesses'] as Map);
    return BusinessModel(
      id: business['id'] as String,
      name: business['name'] as String,
      type: BusinessType.fromJson(business['type'] as String? ?? 'farm'),
      membershipRole: MembershipRole.fromJson(json['role'] as String),
    );
  }

  @override
  List<Object?> get props => [id, name, type, membershipRole];
}
