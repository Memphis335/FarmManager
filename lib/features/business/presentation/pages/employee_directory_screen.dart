import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/session/session_cubit.dart';
import '../bloc/employee_directory_cubit.dart';
import '../widgets/invite_employee_modal.dart';

class EmployeeDirectoryScreen extends StatefulWidget {
  const EmployeeDirectoryScreen({super.key});

  @override
  State<EmployeeDirectoryScreen> createState() =>
      _EmployeeDirectoryScreenState();
}

class _EmployeeDirectoryScreenState extends State<EmployeeDirectoryScreen> {
  @override
  void initState() {
    super.initState();
    _load();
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
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      leading: CircleAvatar(
                        child: Text(
                          (m.fullName ?? '?').characters.first.toUpperCase(),
                        ),
                      ),
                      title: Text(m.fullName ?? m.userId),
                      subtitle: Text('${m.role.name} · ${m.status.toJson()}'),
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
