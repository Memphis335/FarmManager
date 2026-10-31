import 'package:equatable/equatable.dart';

import '../../../../core/domain/domain_enums.dart';

class InvitationPreview extends Equatable {
  const InvitationPreview({
    required this.id,
    required this.businessId,
    required this.businessName,
    required this.contactInfo,
    required this.role,
    required this.status,
    required this.expiresAt,
  });

  final String id;
  final String businessId;
  final String businessName;
  final String contactInfo;
  final MembershipRole role;
  final InvitationStatus status;
  final DateTime expiresAt;

  factory InvitationPreview.fromJson(Map<String, dynamic> json) {
    return InvitationPreview(
      id: json['id'] as String,
      businessId: json['business_id'] as String,
      businessName: json['business_name'] as String,
      contactInfo: json['contact_info'] as String,
      role: MembershipRole.fromJson(json['role'] as String),
      status: InvitationStatus.fromJson(json['status'] as String),
      expiresAt: DateTime.parse(json['expires_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'business_id': businessId,
        'business_name': businessName,
        'contact_info': contactInfo,
        'role': role.toJson(),
        'status': status.toJson(),
        'expires_at': expiresAt.toIso8601String(),
      };

  InvitationPreview copyWith({
    String? id,
    String? businessId,
    String? businessName,
    String? contactInfo,
    MembershipRole? role,
    InvitationStatus? status,
    DateTime? expiresAt,
  }) {
    return InvitationPreview(
      id: id ?? this.id,
      businessId: businessId ?? this.businessId,
      businessName: businessName ?? this.businessName,
      contactInfo: contactInfo ?? this.contactInfo,
      role: role ?? this.role,
      status: status ?? this.status,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  @override
  List<Object?> get props =>
      [id, businessId, businessName, contactInfo, role, status, expiresAt];
}
