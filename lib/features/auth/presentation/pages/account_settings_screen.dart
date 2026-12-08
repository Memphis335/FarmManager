import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/presentation/app_feedback.dart';
import '../../../../core/presentation/widgets/surface_card.dart';
import '../../../../core/session/session_cubit.dart';
import '../../../../core/theme/web_palette.dart';
import '../../../business/presentation/widgets/business_switcher_dropdown.dart';
import '../../../notifications/data/models/notification_preferences.dart';
import '../../../notifications/data/notification_repository.dart';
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
  bool _loadingPreferences = true;
  NotificationPreferences? _preferences;

  @override
  void initState() {
    super.initState();
    final profile = context.read<SessionCubit>().state.profile;
    _name.text = profile?.fullName ?? '';
    _phone.text = profile?.phone ?? '';
    final userId = profile?.id;
    if (userId == null) {
      _loadingPreferences = false;
    } else {
      _loadPreferences(userId);
    }
  }

  NotificationPreferences _currentPreferences() {
    final userId = context.read<SessionCubit>().state.profile?.id ?? '';
    return _preferences ?? NotificationPreferences.defaults(userId);
  }

  Future<void> _loadPreferences(String userId) async {
    final repository = context.read<NotificationRepository>();
    try {
      final preferences = await repository.fetchPreferences(userId);
      if (!mounted) return;
      setState(() {
        _preferences = preferences;
        _loadingPreferences = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingPreferences = false);
      showAppSnackBar(context, 'Could not load notification settings: $e');
    }
  }

  Future<void> _updatePreference(NotificationPreferences next) async {
    final previous = _preferences;
    setState(() => _preferences = next);
    try {
      final saved = await context
          .read<NotificationRepository>()
          .savePreferences(next);
      if (!mounted) return;
      setState(() => _preferences = saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _preferences = previous);
      showAppSnackBar(context, 'Could not save notification settings: $e');
    }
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
                          name.isEmpty
                              ? '?'
                              : name.characters.first.toUpperCase(),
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
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                        ),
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
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Text(
                        'Manage how and when you receive notifications',
                        style: TextStyle(color: WebPalette.muted),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        value: _currentPreferences().taskReminders,
                        onChanged: _loadingPreferences
                            ? null
                            : (value) => _updatePreference(
                                _currentPreferences().copyWith(
                                  taskReminders: value,
                                ),
                              ),
                        title: const Text('Task reminders'),
                        subtitle: const Text(
                          'Due soon and overdue alerts for your assignments',
                        ),
                      ),
                      SwitchListTile(
                        value: _currentPreferences().teamUpdates,
                        onChanged: _loadingPreferences
                            ? null
                            : (value) => _updatePreference(
                                _currentPreferences().copyWith(
                                  teamUpdates: value,
                                ),
                              ),
                        title: const Text('Team updates'),
                        subtitle: const Text(
                          'Assignments, approvals, and other workspace activity',
                        ),
                      ),
                      SwitchListTile(
                        value: _currentPreferences().dailySummary,
                        onChanged: _loadingPreferences
                            ? null
                            : (value) => _updatePreference(
                                _currentPreferences().copyWith(
                                  dailySummary: value,
                                ),
                              ),
                        title: const Text('Daily summary'),
                        subtitle: const Text(
                          'Morning digest. Managers see the workspace; everyone else sees their own tasks',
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Workspace',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Choose the business you are working in',
                                  style: TextStyle(color: WebPalette.muted),
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                context.read<SessionCubit>().signOut(),
                            icon: const Icon(
                              Icons.logout,
                              color: WebPalette.danger,
                            ),
                            label: const Text(
                              'Sign out',
                              style: TextStyle(color: WebPalette.danger),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const BusinessSwitcherDropdown(
                        key: Key('settings-business-switcher'),
                        expanded: true,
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
