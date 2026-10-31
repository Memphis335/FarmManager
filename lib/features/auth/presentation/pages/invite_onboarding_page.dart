import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/invite_service.dart';
import '../bloc/invite_onboarding_bloc.dart';

/// Minimal invite deep-link screen (full UI in milestone 3).
class InviteOnboardingPage extends StatefulWidget {
  const InviteOnboardingPage({
    super.key,
    required this.token,
    required this.inviteService,
  });

  final String token;
  final InviteService inviteService;

  @override
  State<InviteOnboardingPage> createState() => _InviteOnboardingPageState();
}

class _InviteOnboardingPageState extends State<InviteOnboardingPage> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => InviteOnboardingBloc(widget.inviteService)
        ..add(InviteOnboardingStarted(widget.token)),
      child: Scaffold(
        appBar: AppBar(title: const Text('Join workspace')),
        body: BlocBuilder<InviteOnboardingBloc, InviteOnboardingState>(
          builder: (context, state) {
            return switch (state) {
              InviteOnboardingInitial() ||
              InviteOnboardingLoading() =>
                const Center(child: CircularProgressIndicator()),
              InviteOnboardingLoaded(:final preview) ||
              InviteOnboardingAccepting(:final preview) =>
                _InviteForm(
                  businessName: preview.businessName,
                  role: preview.role.name,
                  nameController: _nameController,
                  busy: state is InviteOnboardingAccepting,
                  onAccept: () => context.read<InviteOnboardingBloc>().add(
                        InviteOnboardingAcceptRequested(
                          fullName: _nameController.text.trim().isEmpty
                              ? null
                              : _nameController.text.trim(),
                        ),
                      ),
                ),
              InviteOnboardingAccepted(:final preview) => Center(
                  child: Text('Joined ${preview.businessName}'),
                ),
              InviteOnboardingFailure(:final message) => Center(
                  child: Text(message, textAlign: TextAlign.center),
                ),
            };
          },
        ),
      ),
    );
  }
}

class _InviteForm extends StatelessWidget {
  const _InviteForm({
    required this.businessName,
    required this.role,
    required this.nameController,
    required this.onAccept,
    required this.busy,
  });

  final String businessName;
  final String role;
  final TextEditingController nameController;
  final VoidCallback onAccept;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('You were invited to $businessName as $role'),
          const SizedBox(height: 16),
          TextField(
            controller: nameController,
            decoration: const InputDecoration(labelText: 'Full name'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy ? null : onAccept,
            child: busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Accept invitation'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Sign in via OTP before accepting (AuthService).',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
