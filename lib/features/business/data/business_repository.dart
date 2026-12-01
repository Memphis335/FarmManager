import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/business_model.dart';
import 'models/employee_member.dart';

class BusinessRepository {
  BusinessRepository(this._client);

  final SupabaseClient _client;

  Future<List<BusinessModel>> fetchBusinessesForUser(String userId) async {
    final rows = await _client
        .from('business_memberships')
        .select('role, businesses(id, name, type)')
        .eq('user_id', userId)
        .eq('status', 'active')
        .isFilter('deactivated_at', null);
    return rows
        .map((e) => BusinessModel.fromMembershipRow(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<EmployeeMember>> fetchMembers(String businessId) async {
    final rows = await _client
        .from('business_memberships')
        .select('id, user_id, role, status, deactivated_at')
        .eq('business_id', businessId)
        .order('role');

    final userIds = rows.map((row) => row['user_id'] as String).toList();
    final profiles = userIds.isEmpty
        ? <Map<String, dynamic>>[]
        : (await _client
                .from('users_profiles')
                .select('id, full_name, avatar_url, phone')
                .inFilter('id', userIds))
            .map(Map<String, dynamic>.from)
            .toList();
    final profilesById = {for (final profile in profiles) profile['id']: profile};

    return rows.map((row) {
      final json = Map<String, dynamic>.from(row);
      json['users_profiles'] = profilesById[json['user_id']];
      return EmployeeMember.fromJson(json);
    }).toList();
  }

  Future<String> createBusiness({required String name, String? logoUrl}) async {
    final id = await _client.rpc(
      'create_business',
      params: {'p_name': name, 'p_logo_url': logoUrl},
    );
    return id as String;
  }

  Future<void> deactivateMember(String membershipId) async {
    await _client.from('business_memberships').update({
      'deactivated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', membershipId);
  }

  Future<void> reactivateMember(String membershipId) async {
    await _client.from('business_memberships').update({
      'deactivated_at': null,
      'status': 'active',
    }).eq('id', membershipId);
  }
}
