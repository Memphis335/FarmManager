import '../../../core/domain/domain_enums.dart';
import '../data/models/task_model.dart';

/// Describes a single occurrence of a recurring template.
class TaskOccurrence {
  const TaskOccurrence({
    required this.template,
    required this.dueDate,
  });

  final TaskModel template;
  final DateTime dueDate;
}

/// Pure recurrence evaluation and instance materialization helpers.
class RecurrenceEngine {
  const RecurrenceEngine();

  /// Returns due dates for [template] within [[windowStart], [windowEnd]].
  List<TaskOccurrence> occurrencesInWindow({
    required TaskModel template,
    required DateTime windowStart,
    required DateTime windowEnd,
  }) {
    if (!template.isRecurrenceTemplate || template.dueDate == null) {
      return [];
    }

    final anchor = template.dueDate!.toUtc();
    final start = windowStart.toUtc();
    final end = windowEnd.toUtc();
    if (end.isBefore(start)) return [];

    final dates = <DateTime>[];
    var cursor = anchor;

    while (cursor.isBefore(start)) {
      final next = _nextOccurrence(template.recurrenceRule, cursor, anchor);
      if (next == cursor) break;
      cursor = next;
    }

    while (!cursor.isAfter(end)) {
      if (!cursor.isBefore(start)) {
        dates.add(cursor);
      }
      final next = _nextOccurrence(template.recurrenceRule, cursor, anchor);
      if (next == cursor) break;
      cursor = next;
    }

    return dates
        .map((d) => TaskOccurrence(template: template, dueDate: d))
        .toList();
  }

  /// Builds a concrete task row payload for an occurrence (not persisted).
  TaskModel materializeInstance(TaskOccurrence occurrence) {
    final template = occurrence.template;
    return template.copyWith(
      id: '',
      recurrenceRule: TaskRecurrence.none,
      recurrenceParentId: template.id,
      dueDate: occurrence.dueDate,
    );
  }

  /// Filters templates and returns instances that should exist as of [asOf].
  List<TaskModel> instancesDueForMaterialization({
    required Iterable<TaskModel> templates,
    required Iterable<TaskModel> existingInstances,
    required DateTime asOf,
    Duration lookahead = const Duration(days: 7),
  }) {
    final windowStart = asOf.subtract(const Duration(days: 1));
    final windowEnd = asOf.add(lookahead);
    final existingKeys = {
      for (final t in existingInstances)
        if (t.recurrenceParentId != null && t.dueDate != null)
          _instanceKey(t.recurrenceParentId!, t.dueDate!),
    };

    final results = <TaskModel>[];
    for (final template in templates) {
      if (!template.isRecurrenceTemplate) continue;
      final occurrences = occurrencesInWindow(
        template: template,
        windowStart: windowStart,
        windowEnd: windowEnd,
      );
      for (final occ in occurrences) {
        if (occ.dueDate.isAfter(asOf)) continue;
        final key = _instanceKey(template.id, occ.dueDate);
        if (existingKeys.contains(key)) continue;
        results.add(materializeInstance(occ));
      }
    }
    return results;
  }

  DateTime _nextOccurrence(
    TaskRecurrence rule,
    DateTime after,
    DateTime anchor,
  ) {
    switch (rule) {
      case TaskRecurrence.none:
        return after;
      case TaskRecurrence.daily:
        return after.add(const Duration(days: 1));
      case TaskRecurrence.weekly:
        return after.add(const Duration(days: 7));
      case TaskRecurrence.monthly:
        return _addMonths(after, 1, anchor.day);
    }
  }

  DateTime _addMonths(DateTime from, int months, int anchorDay) {
    var year = from.year;
    var month = from.month + months;
    while (month > 12) {
      month -= 12;
      year += 1;
    }
    while (month < 1) {
      month += 12;
      year -= 1;
    }
    final lastDay = DateTime(year, month + 1, 0).day;
    final day = anchorDay > lastDay ? lastDay : anchorDay;
    return DateTime.utc(year, month, day, from.hour, from.minute, from.second);
  }

  String _instanceKey(String parentId, DateTime dueDate) {
    final d = dueDate.toUtc();
    return '$parentId-${d.year}-${d.month}-${d.day}';
  }
}
