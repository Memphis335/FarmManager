import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/layout/breakpoints.dart';
import '../../../../core/router/post_login_redirect.dart';
import '../../../../core/session/session_cubit.dart';
import '../../../../core/theme/web_palette.dart';
import '../bloc/login_bloc.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LoginBloc, LoginState>(
      listener: (context, state) async {
        if (state.status == LoginStatus.success) {
          await context.read<SessionCubit>().refresh();
          if (!context.mounted) return;
          final next = PostLoginRedirect.location(
            GoRouterState.of(context).uri,
          );
          context.go(next ?? '/home');
        }
      },
      builder: (context, state) {
        final theme = Theme.of(context);
        final desktop = Breakpoints.isDesktop(context);
        final googleReady = AppConstants.isGoogleSignInConfigured;
        final busy =
            state.status == LoginStatus.sending ||
            state.status == LoginStatus.verifying ||
            state.status == LoginStatus.awaitingGoogle;
        return Scaffold(
          backgroundColor: desktop ? WebPalette.canvas : null,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                elevation: 0,
                color: desktop
                    ? WebPalette.card
                    : theme.colorScheme.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Farm Manager',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        kIsWeb
                            ? 'Email: use the 6-digit code or click the magic link (same tab as this app).'
                            : 'Sign in with email or SMS one-time code',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SegmentedButton<LoginMethod>(
                        segments: const [
                          ButtonSegment(
                            value: LoginMethod.email,
                            label: Text('Email'),
                            icon: Icon(Icons.mail_outline),
                          ),
                          ButtonSegment(
                            value: LoginMethod.phone,
                            label: Text('SMS'),
                            icon: Icon(Icons.sms_outlined),
                          ),
                        ],
                        selected: {state.method},
                        onSelectionChanged: (s) => context
                            .read<LoginBloc>()
                            .add(LoginMethodChanged(s.first)),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        decoration: InputDecoration(
                          labelText: state.method == LoginMethod.email
                              ? 'Work email'
                              : 'Mobile number',
                          border: const OutlineInputBorder(),
                        ),
                        keyboardType: state.method == LoginMethod.email
                            ? TextInputType.emailAddress
                            : TextInputType.phone,
                        onChanged: (v) => context.read<LoginBloc>().add(
                          LoginContactChanged(v),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (state.status == LoginStatus.otpSent ||
                          state.status == LoginStatus.verifying ||
                          state.otp.isNotEmpty)
                        TextField(
                          decoration: const InputDecoration(
                            labelText: 'One-time code',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (v) =>
                              context.read<LoginBloc>().add(LoginOtpChanged(v)),
                        ),
                      if (state.message != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          state.message!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                      if (state.error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          state.error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      if (googleReady) ...[
                        OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () => context.read<LoginBloc>().add(
                                  const LoginGoogleRequested(),
                                ),
                          icon: state.status == LoginStatus.awaitingGoogle
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.g_mobiledata),
                          label: const Text('Continue with Google'),
                        ),
                        const SizedBox(height: 12),
                      ],
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () => context.read<LoginBloc>().add(
                                const LoginSendOtpRequested(),
                              ),
                        child: state.status == LoginStatus.sending
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Send code / magic link'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Demo: mara.admin@farm.test (owner), sam.fields@farm.test, jordan.crew@farm.test. Use the code from Mailpit.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => context.read<LoginBloc>().add(
                                const LoginVerifyOtpRequested(),
                              ),
                        child: state.status == LoginStatus.verifying
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Verify code'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
