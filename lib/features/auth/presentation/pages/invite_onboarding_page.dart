import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/post_login_redirect.dart';
import '../../../../core/session/session_cubit.dart';
import '../../domain/invite_service.dart';
import '../../domain/pending_invite_store.dart';
import '../bloc/invite_onboarding_bloc.dart';

/// Invite deep-link onboarding (polished minimal flow).
class InviteOnboardingScreen extends StatefulWidget {
  const InviteOnboardingScreen({
    super.key,
    required this.token,
    required this.inviteService,
    this.pendingInvites,
  });

  final String token;
  final InviteService inviteService;
  final PendingInviteStore? pendingInvites;

  @override
  State<InviteOnboardingScreen> createState() => _InviteOnboardingScreenState();
}

class _InviteOnboardingScreenState extends State<InviteOnboardingScreen> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocProvider(
      create: (_) => InviteOnboardingBloc(
        widget.inviteService,
        pendingInvites: widget.pendingInvites,
      )..add(InviteOnboardingStarted(widget.token)),
      child: Scaffold(
        appBar: AppBar(title: const Text('Join workspace')),
        body: BlocConsumer<InviteOnboardingBloc, InviteOnboardingState>(
          listener: (context, state) {
            if (state is InviteOnboardingAccepted) {
              context.read<SessionCubit>().refresh().then((_) {
                if (context.mounted) context.go('/home');
              });
            }
          },
          builder: (context, state) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Card(
                  elevation: 0,
                  color: theme.colorScheme.surfaceContainerLow,
                  margin: const EdgeInsets.all(24),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: switch (state) {
                      InviteOnboardingInitial() ||
                      InviteOnboardingLoading() =>
                        const Center(child: CircularProgressIndicator()),
                      InviteOnboardingLoaded(:final preview) ||
                      InviteOnboardingAccepting(:final preview) =>
                        _InviteForm(
                          businessName: preview.businessName,
                          role: preview.role.name,
                          contact: preview.contactInfo,
                          nameController: _nameController,
                          busy: state is InviteOnboardingAccepting,
                          onSignIn: () => context.push(
                            PostLoginRedirect.loginLocation(
                              returnTo:
                                  '/invite?token=${Uri.encodeQueryComponent(widget.token)}',
                            ),
                          ),
                          onAccept: () =>
                              context.read<InviteOnboardingBloc>().add(
                                    InviteOnboardingAcceptRequested(
                                      fullName:
                                          _nameController.text.trim().isEmpty
                                              ? null
                                              : _nameController.text.trim(),
                                    ),
                                  ),
                        ),
                      InviteOnboardingAccepted(:final preview) => Text(
                          'Welcome to ${preview.businessName}',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                      InviteOnboardingFailure(:final message) => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(message, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => context.go('/login'),
                              child: const Text('Go to sign in'),
                            ),
                          ],
                        ),
                    },
                  ),
                ),
              ),
            );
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
    required this.contact,
    required this.nameController,
    required this.onAccept,
    required this.onSignIn,
    required this.busy,
  });

  final String businessName;
  final String role;
  final String contact;
  final TextEditingController nameController;
  final VoidCallback onAccept;
  final VoidCallback onSignIn;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          businessName,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text('Role: $role · Invite for $contact'),
        const SizedBox(height: 16),
        TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'Your name',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onSignIn, child: const Text('Sign in first')),
        const SizedBox(height: 8),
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
      ],
    );
  }
}
