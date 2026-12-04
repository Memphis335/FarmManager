import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/features/tasks/data/models/task_assignment_model.dart';
import 'package:farm_manager/features/tasks/data/models/task_completion_model.dart';
import 'package:farm_manager/features/tasks/data/models/task_model.dart';
import 'package:farm_manager/features/tasks/domain/assignment_review.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('approval tasks stay submitted and others complete immediately', () {
    expect(
      statusAfterProofSubmit(requiresApproval: true),
      AssignmentStatus.submitted,
    );
    expect(
      statusAfterProofSubmit(requiresApproval: false),
      AssignmentStatus.completed,
    );
  });

  test('review RPC params only accept completed or rejected', () {
    expect(
      reviewAssignmentParams(
        assignmentId: 'assign-1',
        decision: AssignmentStatus.rejected,
        rejectionReason: '  Retake the photo  ',
      ),
      {
        'p_assignment_id': 'assign-1',
        'p_decision': 'rejected',
        'p_reason': 'Retake the photo',
      },
    );
    expect(
      reviewAssignmentParams(
        assignmentId: 'assign-1',
        decision: AssignmentStatus.completed,
        rejectionReason: '   ',
      )['p_reason'],
      isNull,
    );
    expect(
      () => reviewAssignmentParams(
        assignmentId: 'assign-1',
        decision: AssignmentStatus.submitted,
      ),
      throwsArgumentError,
    );
    expect(rejectionReasonError('  '), isNotNull);
    expect(rejectionReasonError('Fence post is out of frame'), isNull);
  });

  test('pending review lists submitted assignments with the latest proof', () {
    final older = TaskCompletionModel(
      id: 'old',
      taskId: 'fence',
      assignmentId: 'a1',
      completedBy: 'sam',
      completedAt: DateTime.utc(2026, 3, 1),
      notes: 'first try',
    );
    final newer = TaskCompletionModel(
      id: 'new',
      taskId: 'fence',
      assignmentId: 'a1',
      completedBy: 'sam',
      completedAt: DateTime.utc(2026, 3, 2),
      photoUrl: 'biz/fence/sam/photo/a.jpg',
      notes: 'second try',
    );
    final fence = TaskModel(
      id: 'fence',
      businessId: 'biz',
      title: 'Check the north fence',
      createdBy: 'mara',
      requiresApproval: true,
      assignments: const [
        TaskAssignmentModel(
          id: 'a1',
          taskId: 'fence',
          employeeId: 'sam',
          status: AssignmentStatus.submitted,
          employeeName: 'Sam Fields',
        ),
      ],
    );
    final done = TaskModel(
      id: 'count',
      businessId: 'biz',
      title: 'Morning livestock count',
      createdBy: 'mara',
      assignments: const [
        TaskAssignmentModel(
          id: 'a2',
          taskId: 'count',
          employeeId: 'sam',
          status: AssignmentStatus.completed,
        ),
      ],
    );

    final pending = pendingReviewItems(
      tasks: [done, fence],
      completions: [older, newer],
    );

    expect(pending, hasLength(1));
    expect(pending.single.task.id, 'fence');
    expect(pending.single.completion?.id, 'new');
    expect(pending.single.completion?.notes, 'second try');
  });
}
