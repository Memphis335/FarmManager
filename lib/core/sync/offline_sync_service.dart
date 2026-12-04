// Public constructor names stay `localStore` / `taskRepository`. Making those
// initializing formals would rename the parameters to private fields.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../features/tasks/domain/proof_object_path.dart';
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
    Future<bool> Function()? connectivityCheck,
  }) : _localStore = localStore,
       _taskRepository = taskRepository,
       _supabase = supabase,
       _connectivity = connectivity ?? Connectivity(),
       _uuid = uuid ?? const Uuid(),
       _connectivityCheck = connectivityCheck;

  /// Used by tests that should not open the connectivity plugin or Storage.
  @visibleForTesting
  OfflineSyncService.forTest({
    required LocalDatabaseStore localStore,
    required TaskRepository taskRepository,
    Future<bool> Function()? connectivityCheck,
    Uuid? uuid,
  }) : _localStore = localStore,
       _taskRepository = taskRepository,
       _supabase = null,
       _connectivity = null,
       _uuid = uuid ?? const Uuid(),
       _connectivityCheck = connectivityCheck;

  final LocalDatabaseStore _localStore;
  final TaskRepository _taskRepository;
  final SupabaseClient? _supabase;
  final Connectivity? _connectivity;
  final Uuid _uuid;
  final Future<bool> Function()? _connectivityCheck;

  StreamSubscription<List<ConnectivityResult>>? _subscription;

  SupabaseClient get _storageClient {
    final client = _supabase;
    if (client == null) {
      throw StateError('Supabase client is not configured');
    }
    return client;
  }

  Future<void> cacheTasks(Iterable<TaskModel> tasks) async {
    await _localStore.putTasks(tasks.map(LocalTaskMapper.fromRemote));
  }

  Future<List<TaskModel>> readCachedTasks(String businessId) async {
    final rows = await _localStore.tasksForBusiness(businessId);
    return rows.map(LocalTaskMapper.toRemote).toList();
  }

  Future<QueuedCompletion> queueCompletion({
    required String taskRemoteId,
    required String businessId,
    required String completedBy,
    String? notes,
    String? localPhotoPath,
    String? localSignaturePath,
    List<int>? localPhotoBytes,
    List<int>? localSignatureBytes,
    double? gpsLat,
    double? gpsLng,
  }) async {
    final trimmedNotes = notes?.trim();
    final local = QueuedCompletion(
      localId: _uuid.v4(),
      taskRemoteId: taskRemoteId,
      businessId: businessId,
      notes: (trimmedNotes == null || trimmedNotes.isEmpty)
          ? null
          : trimmedNotes,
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
    final connectivity = _connectivity;
    if (connectivity == null) return;
    _subscription ??= connectivity.onConnectivityChanged.listen((results) {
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
    final check = _connectivityCheck;
    if (check != null) return check();
    final connectivity = _connectivity;
    if (connectivity == null) return false;
    final results = await connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// Uploads pending proofs. Also retries failed rows once the device is online
  /// so a dropped connection does not leave the proof stuck.
  Future<void> syncPendingCompletions() async {
    bool online;
    try {
      online = await isOnline();
    } catch (_) {
      return;
    }
    if (!online) return;

    final pending = await _localStore.completionsWithSyncStatus(
      SyncStatus.pending.toJson(),
    );
    final failed = await _localStore.completionsWithSyncStatus(
      SyncStatus.failed.toJson(),
    );

    for (final local in [...pending, ...failed]) {
      try {
        await _syncOne(local);
      } catch (_) {
        local.syncStatus = SyncStatus.failed.toJson();
        await _localStore.updateCompletion(local);
      }
    }
  }

  Future<void> _syncOne(QueuedCompletion local) async {
    final businessId = local.businessId;
    if (businessId == null || businessId.isEmpty) {
      throw StateError(
        'Proof is missing a business id, so it cannot be stored in the private bucket.',
      );
    }

    var photoUrl = local.photoUrl;
    var signatureUrl = local.signatureUrl;

    if (local.localPhotoBytes != null || local.localPhotoPath != null) {
      photoUrl = await _uploadProofBytes(
        bytes: local.localPhotoBytes != null
            ? Uint8List.fromList(local.localPhotoBytes!)
            : Uint8List.fromList(await readFileBytes(local.localPhotoPath!)),
        businessId: businessId,
        taskId: local.taskRemoteId,
        employeeId: local.completedBy,
        kind: ProofObjectPath.photoKind,
        fileNameHint: local.localPhotoPath,
      );
    }
    if (local.localSignatureBytes != null || local.localSignaturePath != null) {
      signatureUrl = await _uploadProofBytes(
        bytes: local.localSignatureBytes != null
            ? Uint8List.fromList(local.localSignatureBytes!)
            : Uint8List.fromList(
                await readFileBytes(local.localSignaturePath!),
              ),
        businessId: businessId,
        taskId: local.taskRemoteId,
        employeeId: local.completedBy,
        kind: ProofObjectPath.signatureKind,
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
      notes: local.notes,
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
  }

  Future<String> _uploadProofBytes({
    required Uint8List bytes,
    required String businessId,
    required String taskId,
    required String employeeId,
    required String kind,
    String? fileNameHint,
  }) async {
    final fileName = ProofObjectPath.proofFileName(
      id: _uuid.v4(),
      kind: kind,
      hint: fileNameHint,
    );
    final storagePath = ProofObjectPath.build(
      businessId: businessId,
      taskId: taskId,
      employeeId: employeeId,
      kind: kind,
      fileName: fileName,
    );
    await _storageClient.storage
        .from(AppConstants.taskProofsBucket)
        .uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(
            contentType: ProofObjectPath.contentTypeFor(fileName),
            upsert: false,
          ),
        );
    return storagePath;
  }
}
