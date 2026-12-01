import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../../../core/domain/domain_enums.dart';
import '../../../../core/presentation/app_feedback.dart';
import '../../../../core/presentation/widgets/surface_card.dart';
import '../../../../core/theme/web_palette.dart';
import '../../../../core/session/session_cubit.dart';
import '../../../auth/domain/auth_service.dart';
import '../../../business/data/models/employee_member.dart';
import '../../../business/domain/business_service.dart';
import '../../data/models/task_model.dart';
import '../../data/task_repository.dart';

class TaskBuilderScreen extends StatefulWidget {
  const TaskBuilderScreen({super.key});

  @override
  State<TaskBuilderScreen> createState() => _TaskBuilderScreenState();
}

class _TaskBuilderScreenState extends State<TaskBuilderScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  TaskPriority _priority = TaskPriority.medium;
  TaskRecurrence _recurrence = TaskRecurrence.none;
  DateTime? _dueDate;
  final _assigneeIds = <String>{};
  bool _requiresApproval = false;
  final _proof = <ProofType>{};
  List<EmployeeMember> _members = [];
  bool _saving = false;
  String? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.read<SessionCubit>().state.selectedBusiness?.id;
    if (id != null && id != _loadedFor) {
      _loadedFor = id;
      _loadMembers();
    }
  }

  Future<void> _loadMembers() async {
    final businessId = context.read<SessionCubit>().state.selectedBusiness?.id;
    if (businessId == null) return;
    final members =
        await context.read<BusinessService>().listEmployees(businessId);
    setState(() => _members = members);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: _dueDate ?? DateTime.now(),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    final session = context.read<SessionCubit>().state;
    final business = session.selectedBusiness;
    final userId = context.read<AuthService>().currentUserId;
    if (business == null || userId == null) return;

    setState(() => _saving = true);
    try {
      final task = TaskModel(
        id: '',
        businessId: business.id,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        assigneeIds: _assigneeIds.toList(),
        assigneeId: _assigneeIds.isEmpty ? null : _assigneeIds.first,
        priority: _priority,
        recurrenceRule: _recurrence,
        proofRequired: _proof.toList(),
        dueDate: _dueDate,
        requiresApproval: _requiresApproval,
        createdBy: userId,
      );
      await context.read<TaskRepository>().insertTask(
            task,
            assigneeIds: _assigneeIds.toList(),
          );
      if (mounted) {
        showAppSnackBar(context, 'Task created');
        _titleController.clear();
        _descriptionController.clear();
        setState(() {
          _proof.clear();
          _dueDate = null;
          _assigneeIds.clear();
          _requiresApproval = false;
        });
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'Failed: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.isDesktop(context)) {
      return _buildWeb(context);
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('New task', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        TextField(
          controller: _titleController,
          decoration: const InputDecoration(
            labelText: 'Title',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descriptionController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Description',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<TaskPriority>(
          initialValue: _priority,
          decoration: const InputDecoration(
            labelText: 'Priority',
            border: OutlineInputBorder(),
          ),
          items: TaskPriority.values
              .map((p) => DropdownMenuItem(value: p, child: Text(p.name)))
              .toList(),
          onChanged: (v) => setState(() => _priority = v ?? _priority),
        ),
        const SizedBox(height: 12),
        Text('Assignees', style: Theme.of(context).textTheme.titleSmall),
        Wrap(
          spacing: 8,
          children: [
            for (final m in _members)
              FilterChip(
                label: Text(m.fullName ?? 'Member'),
                selected: _assigneeIds.contains(m.userId),
                onSelected: (selected) => setState(() {
                  if (selected) {
                    _assigneeIds.add(m.userId);
                  } else {
                    _assigneeIds.remove(m.userId);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<TaskRecurrence>(
          initialValue: _recurrence,
          decoration: const InputDecoration(
            labelText: 'Recurrence',
            border: OutlineInputBorder(),
          ),
          items: TaskRecurrence.values
              .map((r) => DropdownMenuItem(value: r, child: Text(r.name)))
              .toList(),
          onChanged: (v) => setState(() => _recurrence = v ?? _recurrence),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pickDueDate,
          icon: const Icon(Icons.event_outlined),
          label: Text(
            _dueDate == null
                ? 'Set due date'
                : 'Due ${_dueDate!.toLocal().toString().split(' ').first}',
          ),
        ),
        const SizedBox(height: 16),
        Text('Proof required', style: Theme.of(context).textTheme.titleSmall),
        SwitchListTile(
          value: _requiresApproval,
          onChanged: (v) => setState(() => _requiresApproval = v),
          title: const Text('Require administrator approval'),
        ),
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              CheckboxListTile(
                value: _proof.contains(ProofType.photo),
                onChanged: (v) => setState(() {
                  v == true
                      ? _proof.add(ProofType.photo)
                      : _proof.remove(ProofType.photo);
                }),
                title: const Text('Photo'),
              ),
              CheckboxListTile(
                value: _proof.contains(ProofType.signature),
                onChanged: (v) => setState(() {
                  v == true
                      ? _proof.add(ProofType.signature)
                      : _proof.remove(ProofType.signature);
                }),
                title: const Text('Signature'),
              ),
              CheckboxListTile(
                value: _proof.contains(ProofType.gps),
                onChanged: (v) => setState(() {
                  v == true
                      ? _proof.add(ProofType.gps)
                      : _proof.remove(ProofType.gps);
                }),
                title: const Text('GPS location'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Create task'),
        ),
      ],
    );
  }

  Widget _buildWeb(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        const Text(
          'TASK BUILDER & RECURRENCE',
          style: TextStyle(
            color: WebPalette.primary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const Text(
          'Create New Task',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: _WebPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Task Title'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        hintText: 'e.g., Q3 Retail Storefront Inspection',
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Description'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _descriptionController,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText: 'Add clear instructions for the assignee...',
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Assignees'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in _members)
                          FilterChip(
                            label: Text(m.fullName ?? 'Member'),
                            avatar: CircleAvatar(
                              child: Text(
                                (m.fullName ?? '?').characters.first.toUpperCase(),
                              ),
                            ),
                            selected: _assigneeIds.contains(m.userId),
                            onSelected: (selected) => setState(() {
                              if (selected) {
                                _assigneeIds.add(m.userId);
                              } else {
                                _assigneeIds.remove(m.userId);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final p in TaskPriority.values)
                          ChoiceChip(
                            label: Text(p.name),
                            selected: _priority == p,
                            onSelected: (_) => setState(() => _priority = p),
                          ),
                        ActionChip(
                          label: Text(
                            _dueDate == null
                                ? 'Due date'
                                : _dueDate!.toLocal().toString().split(' ').first,
                          ),
                          onPressed: _pickDueDate,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  _WebPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Recurrence', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final r in TaskRecurrence.values)
                              ChoiceChip(
                                label: Text(r.name),
                                selected: _recurrence == r,
                                onSelected: (_) => setState(() => _recurrence = r),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _WebPanel(
                    child: Column(
                      children: [
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Verification', style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        SwitchListTile(
                          value: _proof.contains(ProofType.photo),
                          onChanged: (v) => setState(() {
                            v ? _proof.add(ProofType.photo) : _proof.remove(ProofType.photo);
                          }),
                          title: const Text('Photo proof'),
                          subtitle: const Text('Require image upload on completion'),
                        ),
                        SwitchListTile(
                          value: _proof.contains(ProofType.gps),
                          onChanged: (v) => setState(() {
                            v ? _proof.add(ProofType.gps) : _proof.remove(ProofType.gps);
                          }),
                          title: const Text('Location check-in'),
                          subtitle: const Text('Verify GPS coordinates on site'),
                        ),
                        SwitchListTile(
                          value: _requiresApproval,
                          onChanged: (v) =>
                              setState(() => _requiresApproval = v),
                          title: const Text('Admin approval'),
                          subtitle: const Text(
                            'Hold completions until a manager reviews evidence',
                          ),
                        ),
                        SwitchListTile(
                          value: _proof.contains(ProofType.signature),
                          onChanged: (v) => setState(() {
                            v ? _proof.add(ProofType.signature) : _proof.remove(ProofType.signature);
                          }),
                          title: const Text('Signature'),
                          subtitle: const Text('Collect digital sign-off'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(backgroundColor: WebPalette.primary),
            icon: const Icon(Icons.check),
            label: Text(_saving ? 'Saving…' : 'Save Task'),
          ),
        ),
      ],
    );
  }
}

class _WebPanel extends StatelessWidget {
  const _WebPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(child: child);
  }
}
