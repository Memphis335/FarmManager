import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hand_signature/signature.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/domain/domain_enums.dart';
import '../../../../core/presentation/app_feedback.dart';
import '../../../../core/sync/offline_sync_service.dart';
import '../../../../core/sync/write_bytes.dart';
import '../../../../core/theme/web_palette.dart';
import '../../../auth/domain/auth_service.dart';
import '../../data/models/task_assignment_model.dart';
import '../../data/models/task_model.dart';
import '../../domain/proof_submission.dart';
import '../../domain/task_workflow.dart';

class TaskDetailPanel extends StatefulWidget {
  const TaskDetailPanel({
    super.key,
    required this.task,
    this.onClose,
    this.onCompleted,
    this.showClose = true,
  });

  final TaskModel task;
  final VoidCallback? onClose;
  final VoidCallback? onCompleted;
  final bool showClose;

  @override
  State<TaskDetailPanel> createState() => _TaskDetailPanelState();
}

class _TaskDetailPanelState extends State<TaskDetailPanel> {
  String? _photoPath;
  Uint8List? _photoBytes;
  String? _signaturePath;
  Uint8List? _signatureBytes;
  double? _lat;
  double? _lng;
  bool _submitting = false;
  String? _validationMessage;
  final _signatureControl = HandSignatureControl();
  final _notesController = TextEditingController();

  TaskModel get task => widget.task;

  @override
  void dispose() {
    _notesController.dispose();
    _signatureControl.dispose();
    super.dispose();
  }

  TaskAssignmentModel? _myAssignment(String? userId) {
    if (userId == null) return null;
    for (final assignment in task.assignments) {
      if (assignment.employeeId == userId) return assignment;
    }
    return null;
  }

  bool _locked(AssignmentStatus? status) {
    return status == AssignmentStatus.submitted ||
        status == AssignmentStatus.completed;
  }

  Future<void> _capturePhoto() async {
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: kIsWeb ? ImageSource.gallery : ImageSource.camera,
        imageQuality: 85,
        maxWidth: 2048,
      );
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Could not open the camera or photo library. $e',
      );
      return;
    }
    if (file == null) return;
    final picked = file;
    if (kIsWeb) {
      final bytes = await picked.readAsBytes();
      final name = picked.name;
      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _photoPath = name;
        _validationMessage = null;
      });
    } else {
      final path = picked.path;
      setState(() {
        _photoPath = path;
        _photoBytes = null;
        _validationMessage = null;
      });
    }
  }

  Future<void> _captureLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        showAppSnackBar(
          context,
          'Location permission is required to capture GPS proof.',
        );
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _validationMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, 'Could not capture location. $e');
    }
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
    if (kIsWeb) {
      setState(() {
        _signatureBytes = bytes;
        _signaturePath = 'signature.png';
        _validationMessage = null;
      });
      return;
    }
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/signature-${DateTime.now().millisecondsSinceEpoch}.png';
    await writeBytesToPath(path, bytes);
    if (!mounted) return;
    setState(() {
      _signaturePath = path;
      _signatureBytes = null;
      _validationMessage = null;
    });
  }

  Future<void> _submit() async {
    final userId = context.read<AuthService>().currentUserId;
    if (userId == null) return;
    final mine = _myAssignment(userId);
    if (_locked(mine?.status)) return;
    final sync = context.read<OfflineSyncService>();
    setState(() => _submitting = true);
    try {
      if (_signaturePath == null &&
          _signatureBytes == null &&
          _signatureControl.isFilled) {
        await _saveSignature();
      }
      final message = ProofSubmission.validationMessage(
        required: task.proofRequired,
        hasPhoto: _photoPath != null || _photoBytes != null,
        hasSignature: _signaturePath != null || _signatureBytes != null,
        hasGps: _lat != null && _lng != null,
      );
      if (message != null) {
        if (!mounted) return;
        setState(() => _validationMessage = message);
        showAppSnackBar(context, message);
        return;
      }
      await sync.queueCompletion(
        taskRemoteId: task.id,
        businessId: task.businessId,
        completedBy: userId,
        notes: _notesController.text,
        localPhotoPath: kIsWeb ? null : _photoPath,
        localPhotoBytes: _photoBytes,
        localSignaturePath: kIsWeb ? null : _signaturePath,
        localSignatureBytes: _signatureBytes,
        gpsLat: _lat,
        gpsLng: _lng,
      );
      if (!mounted) return;
      var online = true;
      try {
        online = await sync.isOnline();
      } catch (_) {
        online = true;
      }
      if (!mounted) return;
      final queued = !online
          ? 'Proof saved on this device. It will upload when you are back online.'
          : task.requiresApproval
          ? 'Proof submitted for review'
          : 'Proof queued for sync';
      showAppSnackBar(context, queued);
      widget.onCompleted?.call();
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Submit failed: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final proof = task.proofRequired.toSet();
    final due = task.dueDate?.toLocal();
    final userId = context.read<AuthService>().currentUserId;
    final mine = _myAssignment(userId);
    final locked = _locked(mine?.status);
    final caption = userId == null
        ? null
        : assignmentStatusCaption(task: task, assigneeId: userId);
    final buttonLabel = mine?.status == AssignmentStatus.rejected
        ? 'Resubmit proof'
        : task.requiresApproval
        ? 'Submit for review'
        : 'Mark Complete';
    return Material(
      color: WebPalette.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
            child: Row(
              children: [
                FilledButton.tonal(
                  onPressed: _submitting || locked ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          locked
                              ? (mine?.status == AssignmentStatus.submitted
                                    ? 'Waiting for review'
                                    : 'Completed')
                              : buttonLabel,
                        ),
                ),
                const Spacer(),
                if (widget.showClose && widget.onClose != null)
                  IconButton(
                    tooltip: 'Close',
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                Text(
                  'Due ${due == null ? 'unscheduled' : '${due.month}/${due.day}'}',
                  style: const TextStyle(
                    color: WebPalette.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  task.title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (caption != null) ...[
                  const SizedBox(height: 12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: mine?.status == AssignmentStatus.rejected
                          ? const Color(0xFFFDECEA)
                          : WebPalette.navSelected,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        caption,
                        style: TextStyle(
                          color: mine?.status == AssignmentStatus.rejected
                              ? WebPalette.danger
                              : WebPalette.primaryDeep,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _MetaRow(
                  icon: Icons.people_outline,
                  label: 'Assigned',
                  value: task.assignments.isEmpty
                      ? 'None'
                      : task.assignments
                            .map((a) => a.employeeName ?? a.employeeId)
                            .join(', '),
                ),
                _MetaRow(
                  icon: Icons.flag_outlined,
                  label: 'Priority',
                  value: task.priority.name,
                ),
                _MetaRow(
                  icon: Icons.repeat,
                  label: 'Recurrence',
                  value: task.recurrenceRule.name,
                ),
                const SizedBox(height: 16),
                const Text(
                  'DESCRIPTION',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: WebPalette.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Text(task.description ?? 'No description'),
                if (!locked) ...[
                  const SizedBox(height: 16),
                  TextField(
                    controller: _notesController,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      labelText: 'Notes',
                      hintText: 'Optional note for the reviewer',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (_validationMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _validationMessage!,
                    style: const TextStyle(
                      color: WebPalette.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                const Text(
                  'VERIFICATION REQUIREMENT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: WebPalette.muted,
                  ),
                ),
                const SizedBox(height: 8),
                if (proof.isEmpty)
                  const Text('No proof required to complete this task.'),
                if (proof.contains(ProofType.photo)) ...[
                  FilledButton.icon(
                    onPressed: locked ? null : _capturePhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(
                      _photoPath == null ? 'Add photo proof' : 'Photo attached',
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (proof.contains(ProofType.gps)) ...[
                  OutlinedButton.icon(
                    onPressed: locked ? null : _captureLocation,
                    icon: const Icon(Icons.location_on_outlined),
                    label: Text(
                      _lat == null
                          ? 'Capture GPS'
                          : 'Location ${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)}',
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (proof.contains(ProofType.signature)) ...[
                  const Text('Signature'),
                  const SizedBox(height: 8),
                  IgnorePointer(
                    ignoring: locked,
                    child: Container(
                      height: 160,
                      decoration: BoxDecoration(
                        color: WebPalette.field,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: WebPalette.border),
                      ),
                      child: HandSignature(control: _signatureControl),
                    ),
                  ),
                  if (_signaturePath != null)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('Signature saved'),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: WebPalette.muted),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: WebPalette.muted)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
