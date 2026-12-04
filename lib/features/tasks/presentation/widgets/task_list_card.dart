import 'package:flutter/material.dart';

import '../../../../core/theme/web_palette.dart';
import '../../data/models/task_model.dart';

class TaskListCard extends StatelessWidget {
  const TaskListCard({
    super.key,
    required this.task,
    required this.onTap,
    this.selected = false,
    this.statusLabel,
  });

  final TaskModel task;
  final VoidCallback onTap;
  final bool selected;
  final String? statusLabel;

  @override
  Widget build(BuildContext context) {
    final due = task.dueDate?.toLocal();
    final names = task.assignments
        .map((a) => a.employeeName)
        .whereType<String>()
        .where((n) => n.isNotEmpty)
        .toList();
    final assigneeLabel = names.isNotEmpty
        ? names.join(', ')
        : (task.assigneeIds.isEmpty
              ? 'Unassigned'
              : '${task.assigneeIds.length} assigned');
    final subtitle = [
      assigneeLabel,
      if (due != null) 'Due ${due.month}/${due.day}',
      task.priority.name,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: selected ? WebPalette.navSelected : WebPalette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? WebPalette.primary : WebPalette.border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: WebPalette.muted),
                      ),
                      if (statusLabel != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          statusLabel!,
                          style: TextStyle(
                            color: statusLabel!.startsWith('Rejected')
                                ? WebPalette.danger
                                : WebPalette.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (task.assignments.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 4,
                          children: [
                            for (final a in task.assignments.take(5))
                              CircleAvatar(
                                radius: 12,
                                backgroundImage: a.employeeAvatarUrl != null
                                    ? NetworkImage(a.employeeAvatarUrl!)
                                    : null,
                                child: a.employeeAvatarUrl == null
                                    ? Text(
                                        (a.employeeName ?? '?').characters.first
                                            .toUpperCase(),
                                        style: const TextStyle(fontSize: 10),
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: WebPalette.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
