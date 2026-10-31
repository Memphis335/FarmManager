import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/features/tasks/data/models/task_model.dart';
import 'package:farm_manager/features/tasks/domain/recurrence_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = RecurrenceEngine();

  TaskModel template({
    TaskRecurrence rule = TaskRecurrence.daily,
    DateTime? due,
  }) {
    return TaskModel(
      id: 'tpl-1',
      businessId: 'biz',
      title: 'Feed animals',
      recurrenceRule: rule,
      dueDate: due ?? DateTime.utc(2025, 1, 1),
      createdBy: 'user-1',
    );
  }

  test('daily occurrences in window', () {
    final t = template();
    final occ = engine.occurrencesInWindow(
      template: t,
      windowStart: DateTime.utc(2025, 1, 1),
      windowEnd: DateTime.utc(2025, 1, 3),
    );
    expect(occ.length, 3);
    expect(occ.first.dueDate, DateTime.utc(2025, 1, 1));
  });

  test('materialize skips existing instance keys', () {
    final t = template(due: DateTime.utc(2025, 1, 1));
    final existing = [
      t.copyWith(
        id: 'inst-1',
        recurrenceRule: TaskRecurrence.none,
        recurrenceParentId: 'tpl-1',
        dueDate: DateTime.utc(2025, 1, 1),
      ),
    ];
    final created = engine.instancesDueForMaterialization(
      templates: [t],
      existingInstances: existing,
      asOf: DateTime.utc(2025, 1, 2),
    );
    expect(created.length, 1);
    expect(created.single.dueDate, DateTime.utc(2025, 1, 2));
  });
}
