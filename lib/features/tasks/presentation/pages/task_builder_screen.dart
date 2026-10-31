import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/domain_enums.dart';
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
  String? _assigneeId;
  final _proof = <ProofType>{};
  List<EmployeeMember> _members = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadMembers();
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
        assigneeId: _assigneeId,
        priority: _priority,
        recurrenceRule: _recurrence,
        proofRequired: _proof.toList(),
        dueDate: _dueDate,
        createdBy: userId,
      );
      await context.read<TaskRepository>().insertTask(task);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Task created')),
        );
        _titleController.clear();
        _descriptionController.clear();
        setState(() {
          _proof.clear();
          _dueDate = null;
          _assigneeId = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
        DropdownButtonFormField<String?>(
          initialValue: _assigneeId,
          decoration: const InputDecoration(
            labelText: 'Assignee',
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem(value: null, child: Text('Unassigned')),
            for (final m in _members)
              DropdownMenuItem(
                value: m.userId,
                child: Text(m.fullName ?? m.userId),
              ),
          ],
          onChanged: (v) => setState(() => _assigneeId = v),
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
        CheckboxListTile(
          value: _proof.contains(ProofType.photo),
          onChanged: (v) => setState(() {
            v == true ? _proof.add(ProofType.photo) : _proof.remove(ProofType.photo);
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
            v == true ? _proof.add(ProofType.gps) : _proof.remove(ProofType.gps);
          }),
          title: const Text('GPS location'),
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
}
