import 'package:equatable/equatable.dart';

import '../../../../core/domain/domain_enums.dart';

class UserProfile extends Equatable {
  const UserProfile({
    required this.id,
    this.fullName,
    this.avatarUrl,
    this.phone,
    this.role = ProfileRole.employee,
    this.createdAt,
  });

  final String id;
  final String? fullName;
  final String? avatarUrl;
  final String? phone;
  final ProfileRole role;
  final DateTime? createdAt;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      fullName: json['full_name'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      phone: json['phone'] as String?,
      role: ProfileRole.fromJson(json['role'] as String? ?? 'employee'),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'avatar_url': avatarUrl,
      'phone': phone,
      'role': role.toJson(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  UserProfile copyWith({
    String? id,
    String? fullName,
    String? avatarUrl,
    String? phone,
    ProfileRole? role,
    DateTime? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props =>
      [id, fullName, avatarUrl, phone, role, createdAt];
}
