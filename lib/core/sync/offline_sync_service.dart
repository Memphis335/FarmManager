import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../constants/app_constants.dart';
import '../database/local_task.dart';
import '../domain/domain_enums.dart';
import '../../features/tasks/data/models/task_completion_model.dart';
import '../../features/tasks/data/models/task_model.dart';
import '../../features/tasks/data/task_repository.dart';
import 'local_task_mapper.dart';

/// Persists tasks/completions locally and uploads pending work when online.
class OfflineSyncService {
  OfflineSyncService({
    required this._isar,
    required this._taskRepository,
    required this._supabase,
    Connectivity? connectivity,
    Uuid? uuid,
  })  : _connectivity = connectivity ?? Connectivity(),
        _uuid = uuid ?? const Uuid();

  final Isar _isar;
  final TaskRepository _taskRepository;
  final SupabaseClient _supabase;
  final Connectivity _connectivity;
  final Uuid _uuid;

  StreamSubscription<List<ConnectivityResult>>? _subscription;

  Future<void> cacheTasks(Iterable<TaskModel> tasks) async {
    await _isar.writeTxn(() async {
      for (final task in tasks) {
        await _isar.localTasks.put(LocalTaskMapper.fromRemote(task));
      }
    });
  }

  Future<List<TaskModel>> readCachedTasks(String businessId) async {
    final rows =
        await _isar.localTasks.filter().businessIdEqualTo(businessId).findAll();
    return rows.map((e) => e.toRemote()).toList();
  }

  Future<LocalTaskCompletion> queueCompletion({
    required String taskRemoteId,
    required String completedBy,
    String? localPhotoPath,
    String? localSignaturePath,
    double? gpsLat,
    double? gpsLng,
  }) async {
    final local = LocalTaskCompletion()
      ..localId = _uuid.v4()
      ..taskRemoteId = taskRemoteId
      ..completedBy = completedBy
      ..completedAt = DateTime.now().toUtc()
      ..localPhotoPath = localPhotoPath
      ..localSignaturePath = localSignaturePath
      ..gpsLat = gpsLat
      ..gpsLng = gpsLng
      ..syncStatus = SyncStatus.pending.toJson();

    await _isar.writeTxn(() async {
      await _isar.localTaskCompletions.put(local);
    });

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
    return _isar.localTaskCompletions
        .filter()
        .syncStatusEqualTo(SyncStatus.pending.toJson())
        .count();
  }

  Future<int> countFailedCompletions() async {
    return _isar.localTaskCompletions
        .filter()
        .syncStatusEqualTo(SyncStatus.failed.toJson())
        .count();
  }

  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> syncPendingCompletions() async {
    final pending = await _isar.localTaskCompletions
        .filter()
        .syncStatusEqualTo(SyncStatus.pending.toJson())
        .findAll();

    for (final local in pending) {
      try {
        var photoUrl = local.photoUrl;
        var signatureUrl = local.signatureUrl;

        if (local.localPhotoPath != null) {
          photoUrl = await _uploadProofFile(
            local.localPhotoPath!,
            folder: 'photos',
          );
        }
        if (local.localSignaturePath != null) {
          signatureUrl = await _uploadProofFile(
            local.localSignaturePath!,
            folder: 'signatures',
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

        await _isar.writeTxn(() async {
          await _isar.localTaskCompletions.put(local);
        });
      } catch (_) {
        local.syncStatus = SyncStatus.failed.toJson();
        await _isar.writeTxn(() async {
          await _isar.localTaskCompletions.put(local);
        });
      }
    }
  }

  Future<String> _uploadProofFile(String path, {required String folder}) async {
    final file = File(path);
    final bytes = await file.readAsBytes();
    final name = '${_uuid.v4()}-${file.uri.pathSegments.last}';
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
