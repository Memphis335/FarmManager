import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/presentation/app_feedback.dart';
import '../../../../core/presentation/widgets/surface_card.dart';
import '../../../../core/session/session_cubit.dart';
import '../../../../core/theme/web_palette.dart';
import '../../domain/auth_service.dart';

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;
  bool _reminders = true;
  bool _teamUpdates = true;
  bool _dailySummary = false;

  @override
  void initState() {
    super.initState();
    final profile = context.read<SessionCubit>().state.profile;
    _name.text = profile?.fullName ?? '';
    _phone.text = profile?.phone ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<AuthService>().updateProfile(
            name: _name.text.trim(),
            phone: _phone.text.trim(),
          );
      if (!mounted) return;
      await context.read<SessionCubit>().refresh();
      if (mounted) {
        showAppSnackBar(context, 'Profile saved');
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'Could not save profile: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state;
    final name = session.profile?.fullName ?? 'Your account';
    final business = session.selectedBusiness?.name ?? 'Workspace';

    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              children: [
                _Card(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: WebPalette.navSelected,
                        child: Text(
                          name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 24,
                            color: WebPalette.primaryDeep,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ACCOUNT PROFILE',
                              style: TextStyle(
                                color: WebPalette.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                            Text(
                              name,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Signed in · $business',
                              style: const TextStyle(color: WebPalette.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Personal info',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Basic details visible to your workspace teammates',
                                  style: TextStyle(color: WebPalette.muted),
                                ),
                              ],
                            ),
                          ),
                          FilledButton(
                            onPressed: _saving ? null : _save,
                            style: FilledButton.styleFrom(
                              backgroundColor: WebPalette.primary,
                            ),
                            child: Text(_saving ? 'Saving…' : 'Save changes'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _name,
                        decoration: const InputDecoration(labelText: 'Full name'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _phone,
                        decoration: const InputDecoration(labelText: 'Phone'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Preferences',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                      ),
                      const Text(
                        'Manage how and when you receive notifications',
                        style: TextStyle(color: WebPalette.muted),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        value: _reminders,
                        onChanged: (v) => setState(() => _reminders = v),
                        title: const Text('Task reminders'),
                        subtitle: const Text('Get notified before scheduled due times'),
                      ),
                      SwitchListTile(
                        value: _teamUpdates,
                        onChanged: (v) => setState(() => _teamUpdates = v),
                        title: const Text('Team updates'),
                        subtitle: const Text('Mentions, shared comments, and project activity'),
                      ),
                      SwitchListTile(
                        value: _dailySummary,
                        onChanged: (v) => setState(() => _dailySummary = v),
                        title: const Text('Daily summary'),
                        subtitle: const Text('Morning digest of your upcoming tasks'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _Card(
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Workspace', style: TextStyle(fontWeight: FontWeight.w600)),
                            Text('Switch businesses from the header on smaller screens'),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => context.read<SessionCubit>().signOut(),
                        icon: const Icon(Icons.logout, color: WebPalette.danger),
                        label: const Text(
                          'Sign out',
                          style: TextStyle(color: WebPalette.danger),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(child: child);
  }
}
