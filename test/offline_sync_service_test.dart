import 'package:farm_manager/core/database/memory_local_database_store.dart';
import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/core/sync/offline_sync_service.dart';
import 'package:farm_manager/features/tasks/data/task_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('offline submit stays queued instead of being marked failed', () async {
    final store = MemoryLocalDatabaseStore();
    final service = OfflineSyncService.forTest(
      localStore: store,
      taskRepository: TaskRepository.forTest(),
      connectivityCheck: () async => false,
    );

    await service.queueCompletion(
      taskRemoteId: 'fence',
      businessId: 'biz',
      completedBy: 'sam',
      notes: 'North line',
      localPhotoBytes: const [1, 2, 3],
      gpsLat: 41.1,
      gpsLng: -93.2,
    );
    await Future<void>.delayed(Duration.zero);

    final pending = await store.completionsWithSyncStatus(
      SyncStatus.pending.toJson(),
    );
    final failed = await store.completionsWithSyncStatus(
      SyncStatus.failed.toJson(),
    );
    expect(pending, hasLength(1));
    expect(pending.single.businessId, 'biz');
    expect(pending.single.notes, 'North line');
    expect(pending.single.gpsLat, 41.1);
    expect(failed, isEmpty);
    expect(await service.isOnline(), isFalse);
  });
}
