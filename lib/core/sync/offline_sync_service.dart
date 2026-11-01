import 'dart:async';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../constants/app_constants.dart';
import '../database/local_cache_models.dart';
import '../database/local_database_store.dart';
import '../domain/domain_enums.dart';
import '../../features/tasks/data/models/task_completion_model.dart';
import '../../features/tasks/data/models/task_model.dart';
import '../../features/tasks/data/task_repository.dart';
import 'local_task_mapper.dart';
import 'read_file_bytes.dart';

/// Persists tasks/completions locally and uploads pending work when online.
class OfflineSyncService {
  OfflineSyncService({
    required LocalDatabaseStore localStore,
    required TaskRepository taskRepository,
    required SupabaseClient supabase,
    Connectivity? connectivity,
    Uuid? uuid,
  })  : _localStore = localStore,
        _taskRepository = taskRepository,
        _supabase = supabase,
        _connectivity = connectivity ?? Connectivity(),
        _uuid = uuid ?? const Uuid();

  final LocalDatabaseStore _localStore;
  final TaskRepository _taskRepository;
  final SupabaseClient _supabase;
  final Connectivity _connectivity;
  final Uuid _uuid;

  StreamSubscription<List<ConnectivityResult>>? _subscription;

  Future<void> cacheTasks(Iterable<TaskModel> tasks) async {
    await _localStore.putTasks(
      tasks.map(LocalTaskMapper.fromRemote),
    );
  }

  Future<List<TaskModel>> readCachedTasks(String businessId) async {
    final rows = await _localStore.tasksForBusiness(businessId);
    return rows.map(LocalTaskMapper.toRemote).toList();
  }

  Future<QueuedCompletion> queueCompletion({
    required String taskRemoteId,
    required String completedBy,
    String? localPhotoPath,
    String? localSignaturePath,
    List<int>? localPhotoBytes,
    List<int>? localSignatureBytes,
    double? gpsLat,
    double? gpsLng,
  }) async {
    final local = QueuedCompletion(
      localId: _uuid.v4(),
      taskRemoteId: taskRemoteId,
      completedBy: completedBy,
      completedAt: DateTime.now().toUtc(),
      localPhotoPath: localPhotoPath,
      localSignaturePath: localSignaturePath,
      localPhotoBytes: localPhotoBytes,
      localSignatureBytes: localSignatureBytes,
      gpsLat: gpsLat,
      gpsLng: gpsLng,
      syncStatus: SyncStatus.pending.toJson(),
    );

    await _localStore.putCompletion(local);

    unawaited(syncPendingCompletions());
    return local;
  }

  void startConnectivityListener() {
    _subscription ??= _connectivity.onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online) {
        unawaited(syncPendingCompletions());
      }
    });
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  Future<int> countQueuedCompletions() async {
    final pending = await _localStore.completionsWithSyncStatus(
      SyncStatus.pending.toJson(),
    );
    return pending.length;
  }

  Future<int> countFailedCompletions() async {
    final failed = await _localStore.completionsWithSyncStatus(
      SyncStatus.failed.toJson(),
    );
    return failed.length;
  }

  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> syncPendingCompletions() async {
    final pending = await _localStore.completionsWithSyncStatus(
      SyncStatus.pending.toJson(),
    );

    for (final local in pending) {
      try {
        var photoUrl = local.photoUrl;
        var signatureUrl = local.signatureUrl;

        if (local.localPhotoBytes != null || local.localPhotoPath != null) {
          photoUrl = await _uploadProofBytes(
            bytes: local.localPhotoBytes != null
                ? Uint8List.fromList(local.localPhotoBytes!)
                : Uint8List.fromList(
                    await readFileBytes(local.localPhotoPath!),
                  ),
            folder: 'photos',
            fileNameHint: local.localPhotoPath,
          );
        }
        if (local.localSignatureBytes != null ||
            local.localSignaturePath != null) {
          signatureUrl = await _uploadProofBytes(
            bytes: local.localSignatureBytes != null
                ? Uint8List.fromList(local.localSignatureBytes!)
                : Uint8List.fromList(
                    await readFileBytes(local.localSignaturePath!),
                  ),
            folder: 'signatures',
            fileNameHint: local.localSignaturePath,
          );
        }

        final payload = TaskCompletionModel(
          id: local.remoteId ?? local.localId,
          taskId: local.taskRemoteId,
          completedBy: local.completedBy,
          completedAt: local.completedAt,
          photoUrl: photoUrl,
          signatureUrl: signatureUrl,
          gpsLat: local.gpsLat,
          gpsLng: local.gpsLng,
          syncStatus: SyncStatus.pending,
        );

        final remote = await _taskRepository.insertCompletion(payload);
        await _taskRepository.markCompletionSynced(remote.id);

        local.remoteId = remote.id;
        local.photoUrl = remote.photoUrl;
        local.signatureUrl = remote.signatureUrl;
        local.syncStatus = SyncStatus.synced.toJson();
        local.localPhotoPath = null;
        local.localSignaturePath = null;
        local.localPhotoBytes = null;
        local.localSignatureBytes = null;

        await _localStore.updateCompletion(local);
      } catch (_) {
        local.syncStatus = SyncStatus.failed.toJson();
        await _localStore.updateCompletion(local);
      }
    }
  }

  Future<String> _uploadProofBytes({
    required Uint8List bytes,
    required String folder,
    String? fileNameHint,
  }) async {
    final suffix = fileNameHint != null && fileNameHint.contains('.')
        ? fileNameHint.split('/').last
        : 'proof.bin';
    final name = '${_uuid.v4()}-$suffix';
    final storagePath = '$folder/$name';
    await _supabase.storage.from(AppConstants.taskProofsBucket).uploadBinary(
          storagePath,
          bytes,
        );
    return _supabase.storage.from(AppConstants.taskProofsBucket).getPublicUrl(
          storagePath,
        );
  }
}
