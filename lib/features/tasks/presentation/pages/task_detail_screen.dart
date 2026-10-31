import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hand_signature/signature.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/domain/domain_enums.dart';
import '../../../../core/sync/offline_sync_service.dart';
import '../../../auth/domain/auth_service.dart';
import '../../data/models/task_model.dart';
import '../../data/task_repository.dart';

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  TaskModel? _task;
  String? _photoPath;
  String? _signaturePath;
  double? _lat;
  double? _lng;
  bool _loading = true;
  bool _submitting = false;
  final _signatureControl = HandSignatureControl();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final task =
        await context.read<TaskRepository>().fetchTaskById(widget.taskId);
    if (!mounted) return;
    setState(() {
      _task = task;
      _loading = false;
    });
  }

  Future<void> _capturePhoto() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.camera);
    if (file != null) setState(() => _photoPath = file.path);
  }

  Future<void> _captureLocation() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    final pos = await Geolocator.getCurrentPosition();
    setState(() {
      _lat = pos.latitude;
      _lng = pos.longitude;
    });
  }

  Future<void> _saveSignature() async {
    final byteData = await _signatureControl.toImage(
      color: Colors.black,
      background: Colors.white,
    );
    if (byteData == null) return;
    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/signature-${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(bytes);
    setState(() => _signaturePath = file.path);
  }

  Future<void> _submit() async {
    final task = _task;
    final userId = context.read<AuthService>().currentUserId;
    final sync = context.read<OfflineSyncService>();
    if (task == null || userId == null) return;

    setState(() => _submitting = true);
    try {
      if (_signaturePath == null && _signatureControl.isFilled) {
        await _saveSignature();
      }
      await sync.queueCompletion(
            taskRemoteId: task.id,
            completedBy: userId,
            localPhotoPath: _photoPath,
            localSignaturePath: _signaturePath,
            gpsLat: _lat,
            gpsLng: _lng,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Proof queued for sync')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Submit failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final task = _task;
    if (task == null) {
      return const Scaffold(body: Center(child: Text('Task not found')));
    }

    final proof = task.proofRequired.toSet();

    return Scaffold(
      appBar: AppBar(title: Text(task.title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (task.description != null) Text(task.description!),
          const SizedBox(height: 16),
          if (proof.contains(ProofType.photo)) ...[
            FilledButton.icon(
              onPressed: _capturePhoto,
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Take photo'),
            ),
            if (_photoPath != null) Text('Photo: $_photoPath'),
            const SizedBox(height: 12),
          ],
          if (proof.contains(ProofType.signature)) ...[
            Text('Signature', style: Theme.of(context).textTheme.titleSmall),
            Container(
              height: 180,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: HandSignature(control: _signatureControl),
            ),
            const SizedBox(height: 8),
            if (_signaturePath != null) Text('Saved: $_signaturePath'),
            const SizedBox(height: 12),
          ],
          if (proof.contains(ProofType.gps)) ...[
            OutlinedButton.icon(
              onPressed: _captureLocation,
              icon: const Icon(Icons.location_on_outlined),
              label: const Text('Capture GPS'),
            ),
            if (_lat != null && _lng != null) Text('Location: $_lat, $_lng'),
            const SizedBox(height: 12),
          ],
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Submit proof'),
          ),
        ],
      ),
    );
  }
}
