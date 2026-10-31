import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/domain/domain_enums.dart';
import 'models/invitation_preview.dart';

class InviteRepository {
  InviteRepository(this._client);

  final SupabaseClient _client;

  Future<InvitationPreview?> fetchInvitationByToken(String token) async {
    final rows = await _client.rpc(
      'get_invitation_by_token',
      params: {'p_token': token},
    );
    if (rows is! List || rows.isEmpty) return null;
    final map = Map<String, dynamic>.from(rows.first as Map);
    return InvitationPreview.fromJson(map);
  }

  Future<({String invitationId, String token, String deepLink})> createInvitation({
    required String businessId,
    required String contactInfo,
    required MembershipRole role,
    required String inviteBaseUrl,
  }) async {
    final row = await _client
        .from('invitations')
        .insert({
          'business_id': businessId,
          'contact_info': contactInfo,
          'role': role.toJson(),
        })
        .select('id, token')
        .single();
    final id = row['id'] as String;
    final token = row['token'] as String;
    final deepLink = _buildDeepLink(inviteBaseUrl, token);
    return (invitationId: id, token: token, deepLink: deepLink);
  }

  Future<String> acceptInvitation(String token) async {
    final membershipId = await _client.rpc(
      'accept_invitation',
      params: {'p_token': token},
    );
    return membershipId as String;
  }

  static String _buildDeepLink(String baseUrl, String token) {
    final uri = Uri.parse(baseUrl);
    return uri.replace(path: '/invite', queryParameters: {'token': token}).toString();
  }
}
