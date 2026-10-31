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
        .eq('status', 'active');
    return rows
        .map((e) => BusinessModel.fromMembershipRow(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<EmployeeMember>> fetchMembers(String businessId) async {
    final rows = await _client
        .from('business_memberships')
        .select(
          'id, user_id, role, status, users_profiles(full_name, avatar_url, phone)',
        )
        .eq('business_id', businessId)
        .order('role');
    return rows
        .map((e) => EmployeeMember.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}
