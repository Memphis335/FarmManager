import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  MembershipRole _role = MembershipRole.employee;
  bool _sending = false;
  bool _copied = false;
  String? _deepLink;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    setState(() {
      _sending = true;
      _error = null;
      _copied = false;
    });
    try {
      final result = await context.read<InviteService>().sendInvite(
        businessId: widget.businessId,
        email: _emailController.text.trim(),
        role: _role,
      );
      if (!mounted) return;
      setState(() {
        _deepLink = result.deepLink;
        _error = result.emailError;
      });
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() {
        _error = 'The invitation could not be created. $error';
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _copyLink() async {
    final link = _deepLink;
    if (link == null) return;
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Invite teammate'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Email address',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => validateInviteEmail(value ?? ''),
                  onFieldSubmitted: (_) => _send(),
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
                        (role) => DropdownMenuItem(
                          value: role,
                          child: Text(role.name),
                        ),
                      )
                      .toList(),
                  onChanged: _sending
                      ? null
                      : (value) => setState(() => _role = value ?? _role),
                ),
                if (_deepLink != null) ...[
                  const SizedBox(height: 12),
                  Text('Invite link', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 4),
                  SelectableText(_deepLink!, key: const Key('invite-link')),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _copyLink,
                      icon: Icon(_copied ? Icons.check : Icons.copy),
                      label: Text(_copied ? 'Copied' : 'Copy link'),
                    ),
                  ),
                ],
                if (_deepLink != null && _error == null) ...[
                  Text('Email sent.', style: theme.textTheme.bodyMedium),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    key: const Key('invite-send-error'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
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
