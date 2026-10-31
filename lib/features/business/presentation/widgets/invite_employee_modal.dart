import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/domain_enums.dart';
import '../../../auth/domain/invite_service.dart';

class InviteEmployeeModal extends StatefulWidget {
  const InviteEmployeeModal({super.key, required this.businessId});

  final String businessId;

  @override
  State<InviteEmployeeModal> createState() => _InviteEmployeeModalState();
}

class _InviteEmployeeModalState extends State<InviteEmployeeModal> {
  final _contactController = TextEditingController();
  MembershipRole _role = MembershipRole.employee;
  bool _sending = false;
  String? _deepLink;
  String? _error;

  @override
  void dispose() {
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final result = await context.read<InviteService>().sendInvite(
            businessId: widget.businessId,
            contactInfo: _contactController.text.trim(),
            role: _role,
          );
      setState(() => _deepLink = result.deepLink);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Invite teammate'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _contactController,
              decoration: const InputDecoration(
                labelText: 'Email or phone',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<MembershipRole>(
              initialValue: _role,
              decoration: const InputDecoration(
                labelText: 'Role',
                border: OutlineInputBorder(),
              ),
              items: MembershipRole.values
                  .map(
                    (r) => DropdownMenuItem(value: r, child: Text(r.name)),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _role = v ?? _role),
            ),
            if (_deepLink != null) ...[
              const SizedBox(height: 12),
              SelectableText('Invite link: $_deepLink'),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: _sending ? null : _send,
          child: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Send invite'),
        ),
      ],
    );
  }
}
