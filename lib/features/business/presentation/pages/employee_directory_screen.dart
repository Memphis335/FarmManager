import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../../../core/presentation/widgets/surface_card.dart';
import '../../../../core/domain/domain_enums.dart';
import '../../../../core/session/session_cubit.dart';
import '../../domain/business_service.dart';
import '../../../../core/theme/web_palette.dart';
import '../../data/models/employee_member.dart';
import '../bloc/employee_directory_cubit.dart';
import '../widgets/invite_employee_modal.dart';

class EmployeeDirectoryScreen extends StatefulWidget {
  const EmployeeDirectoryScreen({super.key});

  @override
  State<EmployeeDirectoryScreen> createState() =>
      _EmployeeDirectoryScreenState();
}

class _EmployeeDirectoryScreenState extends State<EmployeeDirectoryScreen> {
  String? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.read<SessionCubit>().state.selectedBusiness?.id;
    if (id != null && id != _loadedFor) {
      _loadedFor = id;
      _load();
    }
  }

  void _load() {
    final id = context.read<SessionCubit>().state.selectedBusiness?.id;
    if (id != null) context.read<EmployeeDirectoryCubit>().load(id);
  }

  Future<void> _openInvite() async {
    final businessId = context.read<SessionCubit>().state.selectedBusiness?.id;
    if (businessId == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => InviteEmployeeModal(businessId: businessId),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EmployeeDirectoryCubit, EmployeeDirectoryState>(
      builder: (context, state) {
        if (Breakpoints.isDesktop(context) &&
            state.status != EmployeeDirectoryStatus.loading &&
            state.status != EmployeeDirectoryStatus.failure) {
          return _WebTeamTable(members: state.members, onInvite: _openInvite);
        }

        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _openInvite,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Invite'),
          ),
          body: switch (state.status) {
            EmployeeDirectoryStatus.loading =>
              const Center(child: CircularProgressIndicator()),
            EmployeeDirectoryStatus.failure =>
              Center(child: Text(state.error ?? 'Error')),
            _ => RefreshIndicator(
                onRefresh: () async => _load(),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: state.members.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final m = state.members[index];
                    return SurfaceCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundImage: m.avatarUrl != null
                              ? NetworkImage(m.avatarUrl!)
                              : null,
                          child: m.avatarUrl == null
                              ? Text(
                                  (m.fullName ?? '?')
                                      .characters
                                      .first
                                      .toUpperCase(),
                                )
                              : null,
                        ),
                        title: Text(m.fullName ?? m.userId),
                        subtitle: Text('${m.role.name} · ${m.status.toJson()}'),
                        trailing: m.role == MembershipRole.owner
                            ? null
                            : IconButton(
                                tooltip: m.deactivatedAt == null
                                    ? 'Deactivate'
                                    : 'Reactivate',
                                onPressed: () async {
                                  final svc = context.read<BusinessService>();
                                  if (m.deactivatedAt == null) {
                                    await svc.deactivateMember(m.membershipId);
                                  } else {
                                    await svc.reactivateMember(m.membershipId);
                                  }
                                  _load();
                                },
                                icon: Icon(
                                  m.deactivatedAt == null
                                      ? Icons.person_off_outlined
                                      : Icons.person_add_alt_1,
                                ),
                              ),
                      ),
                    );
                  },
                ),
              ),
          },
        );
      },
    );
  }
}

class _WebTeamTable extends StatelessWidget {
  const _WebTeamTable({required this.members, required this.onInvite});

  final List<EmployeeMember> members;
  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        Row(
          children: [
            Text(
              'Team',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(width: 12),
            Text(
              '${members.length} members',
              style: const TextStyle(color: WebPalette.muted),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: onInvite,
              style: FilledButton.styleFrom(
                backgroundColor: WebPalette.primary,
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Invite'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('NAME')),
              DataColumn(label: Text('ROLE')),
              DataColumn(label: Text('STATUS')),
            ],
            rows: [
              for (final m in members)
                DataRow(
                  cells: [
                    DataCell(Text(m.fullName ?? m.userId)),
                    DataCell(Text(m.role.name)),
                    DataCell(Text(m.status.toJson())),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
