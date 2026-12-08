import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/domain/domain_enums.dart';
import '../domain/invite_email.dart';
import 'models/invitation_preview.dart';

class InviteRepository {
  InviteRepository(SupabaseClient client) : _client = client;

  /// Network methods are overridden in tests. They never touch a client.
  @visibleForTesting
  InviteRepository.forTest() : _client = null;

  final SupabaseClient? _client;

  SupabaseClient get _db {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase client is not configured');
    }
    return client;
  }

  Future<InvitationPreview?> fetchInvitationByToken(String token) async {
    final rows = await _db.rpc(
      'get_invitation_by_token',
      params: {'p_token': token},
    );
    if (rows is! List || rows.isEmpty) return null;
    final map = Map<String, dynamic>.from(rows.first as Map);
    return InvitationPreview.fromJson(map);
  }

  Future<({String invitationId, String token, String deepLink})>
  createInvitation({
    required String businessId,
    required String contactInfo,
    required MembershipRole role,
    required String inviteBaseUrl,
  }) async {
    final row = await _db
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
    final deepLink = buildInviteDeepLink(inviteBaseUrl, token);
    return (invitationId: id, token: token, deepLink: deepLink);
  }

  /// Calls the send-invite Edge Function. The user JWT authorizes the call.
  /// GoTrue sends the message with the service role on the server.
  Future<void> deliverInviteEmail({required String invitationId}) async {
    try {
      final response = await _db.functions.invoke(
        'send-invite',
        body: {'invitation_id': invitationId},
      );
      final data = response.data;
      final failed = data is Map && data['ok'] == false;
      if (failed || response.status >= 400) {
        throw InviteEmailException(
          inviteEmailFailureMessage(
            status: response.status,
            code: inviteEmailErrorCode(data),
          ),
        );
      }
    } on InviteEmailException {
      rethrow;
    } on FunctionException catch (error) {
      throw InviteEmailException(
        inviteEmailFailureMessage(
          status: error.status,
          code: inviteEmailErrorCode(error.details),
        ),
      );
    }
  }

  /// Pending invitation token for the signed-in user's email, if one exists.
  ///
  /// Used when the person signs in without the email link still in the URL.
  Future<String?> fetchPendingInvitationTokenForCurrentUser() async {
    final result = await _db.rpc('get_pending_invitation_for_current_user');
    if (result is! String) return null;
    final token = result.trim();
    if (token.isEmpty) return null;
    return token;
  }

  Future<String> acceptInvitation(String token) async {
    final membershipId = await _db.rpc(
      'accept_invitation',
      params: {'p_token': token},
    );
    return membershipId as String;
  }

  static String buildInviteDeepLink(String baseUrl, String token) {
    final uri = Uri.parse(baseUrl);
    return uri
        .replace(path: '/invite', queryParameters: {'token': token})
        .toString();
  }
}
