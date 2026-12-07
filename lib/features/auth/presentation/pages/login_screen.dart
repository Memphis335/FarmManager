import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/router/post_login_redirect.dart';
import '../../../../core/session/session_cubit.dart';
import '../../../../core/theme/app_spacing.dart';
import '../bloc/login_bloc.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/google_sign_in_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.googleSignInEnabled});

  /// Null follows [AppConstants.isGoogleSignInConfigured].
  final bool? googleSignInEnabled;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _otpPattern = RegExp(r'^\d{6}$');

  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _emailFocus = FocusNode();
  final _otpFocus = FocusNode();

  var _emailTouched = false;
  var _submitAttempted = false;
  var _otpTouched = false;
  var _otpAttempted = false;
  var _revealOtp = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<LoginBloc>().state;
    _email.text = state.contact;
    _otp.text = state.otp;
    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus && mounted) {
        setState(() => _emailTouched = true);
      }
    });
    _otpFocus.addListener(() {
      if (!_otpFocus.hasFocus && mounted) {
        setState(() => _otpTouched = true);
      }
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _otp.dispose();
    _emailFocus.dispose();
    _otpFocus.dispose();
    super.dispose();
  }

  bool get _googleReady =>
      widget.googleSignInEnabled ?? AppConstants.isGoogleSignInConfigured;

  String? _emailError() {
    if (!_emailTouched && !_submitAttempted) return null;
    final value = _email.text.trim();
    if (value.isEmpty) return 'Enter your work email';
    if (!_emailPattern.hasMatch(value)) return 'Enter a valid email address';
    return null;
  }

  String? _otpError() {
    if (!_otpTouched && !_otpAttempted) return null;
    final value = _otp.text.trim();
    if (value.isEmpty) return 'Enter the 6-digit code';
    if (!_otpPattern.hasMatch(value)) return 'The code is 6 digits';
    return null;
  }

  bool _isBusy(LoginStatus status) {
    return status == LoginStatus.sending ||
        status == LoginStatus.verifying ||
        status == LoginStatus.awaitingGoogle;
  }

  void _send() {
    if (_isBusy(context.read<LoginBloc>().state.status)) return;
    setState(() => _submitAttempted = true);
    if (_emailError() != null) return;
    context.read<LoginBloc>().add(const LoginSendOtpRequested());
  }

  void _verify() {
    if (_isBusy(context.read<LoginBloc>().state.status)) return;
    setState(() {
      _submitAttempted = true;
      _otpAttempted = true;
      _revealOtp = true;
    });
    if (_emailError() != null || _otpError() != null) return;
    context.read<LoginBloc>().add(const LoginVerifyOtpRequested());
  }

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
        final scheme = theme.colorScheme;
        final busy =
            state.status == LoginStatus.sending ||
            state.status == LoginStatus.verifying ||
            state.status == LoginStatus.awaitingGoogle;
        final showOtp =
            _revealOtp ||
            state.status == LoginStatus.otpSent ||
            state.status == LoginStatus.verifying ||
            state.otp.isNotEmpty;
        final lead = kIsWeb
            ? 'Enter your work email. We send a 6-digit code and a magic link that opens in this same tab.'
            : 'Enter your work email. We send a one-time code.';

        return AuthScaffold(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('Sign in', style: theme.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.x1),
              Text(
                lead,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.x1),
              Text(
                'New to Farm Manager? The same code creates your account.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.x3),
              TextField(
                key: const Key('login-email'),
                controller: _email,
                focusNode: _emailFocus,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.send,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (value) {
                  context.read<LoginBloc>().add(LoginContactChanged(value));
                },
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  labelText: 'Work email',
                  hintText: 'name@farm.com',
                  errorText: _emailError(),
                  prefixIcon: const Icon(Icons.mail_outline),
                ),
              ),
              AnimatedSwitcher(
                duration: authMotion(
                  context,
                  const Duration(milliseconds: 240),
                ),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final slide = Tween<Offset>(
                    begin: const Offset(0, 0.08),
                    end: Offset.zero,
                  ).animate(animation);
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(position: slide, child: child),
                  );
                },
                child: showOtp
                    ? Padding(
                        key: const Key('login-otp-slot'),
                        padding: const EdgeInsets.only(top: AppSpacing.x2),
                        child: TextField(
                          key: const Key('login-otp'),
                          controller: _otp,
                          focusNode: _otpFocus,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          onChanged: (value) {
                            context.read<LoginBloc>().add(
                              LoginOtpChanged(value),
                            );
                          },
                          onSubmitted: (_) => _verify(),
                          decoration: InputDecoration(
                            labelText: 'One-time code',
                            hintText: '6-digit code',
                            errorText: _otpError(),
                            prefixIcon: const Icon(Icons.pin_outlined),
                          ),
                        ),
                      )
                    : const SizedBox(
                        key: Key('login-otp-hidden'),
                        width: double.infinity,
                      ),
              ),
              if (state.message != null) ...[
                const SizedBox(height: AppSpacing.x2),
                _Notice(
                  message: state.message!,
                  background: scheme.primaryContainer,
                  foreground: scheme.onPrimaryContainer,
                  icon: Icons.mark_email_read_outlined,
                ),
              ],
              if (state.error != null) ...[
                const SizedBox(height: AppSpacing.x2),
                _Notice(
                  message: state.error!,
                  background: scheme.errorContainer,
                  foreground: scheme.onErrorContainer,
                  icon: Icons.error_outline,
                  live: true,
                ),
              ],
              const SizedBox(height: AppSpacing.x3),
              FilledButton(
                key: const Key('login-send'),
                onPressed: busy ? null : _send,
                child: state.status == LoginStatus.sending
                    ? SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onPrimary,
                          semanticsLabel: 'Sending sign-in code',
                        ),
                      )
                    : const Text('Send code / magic link'),
              ),
              const SizedBox(height: AppSpacing.x1),
              OutlinedButton(
                key: const Key('login-verify'),
                onPressed: busy ? null : _verify,
                child: state.status == LoginStatus.verifying
                    ? SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.primary,
                          semanticsLabel: 'Checking code',
                        ),
                      )
                    : const Text('Verify code'),
              ),
              if (_googleReady) ...[
                const SizedBox(height: AppSpacing.x3),
                const OrDivider(),
                const SizedBox(height: AppSpacing.x3),
                GoogleSignInButton(
                  key: const Key('login-google'),
                  busy: state.status == LoginStatus.awaitingGoogle,
                  onPressed: busy
                      ? null
                      : () => context.read<LoginBloc>().add(
                          const LoginGoogleRequested(),
                        ),
                ),
              ],
              const SizedBox(height: AppSpacing.x3),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.x2),
                  child: Text(
                    'Demo: mara.admin@farm.test (owner), sam.fields@farm.test, jordan.crew@farm.test. Use the code from Mailpit.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.message,
    required this.background,
    required this.foreground,
    required this.icon,
    this.live = false,
  });

  final String message;
  final Color background;
  final Color foreground;
  final IconData icon;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: foreground, height: 1.4);
    final banner = DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: foreground),
            const SizedBox(width: AppSpacing.x1),
            Expanded(child: Text(message, style: text)),
          ],
        ),
      ),
    );
    if (!live) return banner;
    return Semantics(liveRegion: true, child: banner);
  }
}
