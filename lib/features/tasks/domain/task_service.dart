import '../data/models/task_model.dart';
import '../data/task_repository.dart';
import 'recurrence_engine.dart';

class TaskService {
  TaskService({
    required this._taskRepository,
    RecurrenceEngine? recurrenceEngine,
  }) : _recurrenceEngine = recurrenceEngine ?? const RecurrenceEngine();

  final TaskRepository _taskRepository;
  final RecurrenceEngine _recurrenceEngine;

  Future<List<TaskModel>> listTasks(String businessId) {
    return _taskRepository.fetchTasksForBusiness(businessId);
  }

  /// Evaluates recurring templates and persists missing instances through [asOf].
  Future<List<TaskModel>> materializeDueRecurrences({
    required String businessId,
    DateTime? asOf,
    Duration lookahead = const Duration(days: 7),
  }) async {
    final now = asOf ?? DateTime.now().toUtc();
    final all = await _taskRepository.fetchTasksForBusiness(businessId);
    final templates =
        all.where((t) => t.isRecurrenceTemplate).toList(growable: false);
    final instances = all.where((t) => t.recurrenceParentId != null);

    final toCreate = _recurrenceEngine.instancesDueForMaterialization(
      templates: templates,
      existingInstances: instances,
      asOf: now,
      lookahead: lookahead,
    );

    if (toCreate.isEmpty) return [];
    return _taskRepository.insertTaskInstances(toCreate);
  }

  RecurrenceEngine get recurrenceEngine => _recurrenceEngine;
}
