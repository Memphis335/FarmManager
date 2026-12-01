enum BusinessType {
  farm,
  company,
  cooperative,
  other;

  static BusinessType fromJson(String value) {
    return BusinessType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => BusinessType.other,
    );
  }

  String toJson() => name;
}

enum ProfileRole {
  owner,
  manager,
  employee;

  static ProfileRole fromJson(String value) {
    return ProfileRole.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ProfileRole.employee,
    );
  }

  String toJson() => name;
}

enum MembershipRole {
  owner,
  manager,
  employee;

  static MembershipRole fromJson(String value) {
    return MembershipRole.values.firstWhere(
      (e) => e.name == value,
      orElse: () => MembershipRole.employee,
    );
  }

  String toJson() => name;
}

enum MembershipStatus {
  active,
  pendingInvite,
  deactivated;

  static MembershipStatus fromJson(String value) {
    return switch (value) {
      'pending_invite' => MembershipStatus.pendingInvite,
      'deactivated' => MembershipStatus.deactivated,
      _ => MembershipStatus.active,
    };
  }

  String toJson() => switch (this) {
        MembershipStatus.pendingInvite => 'pending_invite',
        MembershipStatus.deactivated => 'deactivated',
        MembershipStatus.active => 'active',
      };
}

enum AssignmentStatus {
  pending,
  inProgress,
  submitted,
  completed,
  rejected,
  cancelled;

  static AssignmentStatus fromJson(String value) {
    return switch (value) {
      'in_progress' => AssignmentStatus.inProgress,
      'submitted' => AssignmentStatus.submitted,
      'completed' => AssignmentStatus.completed,
      'rejected' => AssignmentStatus.rejected,
      'cancelled' => AssignmentStatus.cancelled,
      _ => AssignmentStatus.pending,
    };
  }

  String toJson() => switch (this) {
        AssignmentStatus.inProgress => 'in_progress',
        AssignmentStatus.submitted => 'submitted',
        AssignmentStatus.completed => 'completed',
        AssignmentStatus.rejected => 'rejected',
        AssignmentStatus.cancelled => 'cancelled',
        AssignmentStatus.pending => 'pending',
      };

  bool get isOpen =>
      this == AssignmentStatus.pending ||
      this == AssignmentStatus.inProgress ||
      this == AssignmentStatus.rejected;
}

enum InvitationStatus {
  pending,
  accepted,
  expired,
  revoked;

  static InvitationStatus fromJson(String value) {
    return InvitationStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => InvitationStatus.pending,
    );
  }

  String toJson() => name;
}

enum TaskPriority {
  low,
  medium,
  high,
  critical;

  static TaskPriority fromJson(String value) {
    return TaskPriority.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TaskPriority.medium,
    );
  }

  String toJson() => name;
}

enum TaskRecurrence {
  none,
  daily,
  weekly,
  monthly;

  static TaskRecurrence fromJson(String value) {
    return TaskRecurrence.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TaskRecurrence.none,
    );
  }

  String toJson() => name;
}

enum ProofType {
  photo,
  signature,
  gps;

  static ProofType fromJson(String value) {
    return ProofType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ProofType.photo,
    );
  }

  String toJson() => name;
}

enum SyncStatus {
  pending,
  synced,
  failed;

  static SyncStatus fromJson(String value) {
    return SyncStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SyncStatus.pending,
    );
  }

  String toJson() => name;
}

List<ProofType> proofTypesFromJson(List<dynamic>? raw) {
  if (raw == null) return [];
  return raw.map((e) => ProofType.fromJson(e as String)).toList();
}

List<String> proofTypesToJson(List<ProofType> types) =>
    types.map((e) => e.toJson()).toList();
