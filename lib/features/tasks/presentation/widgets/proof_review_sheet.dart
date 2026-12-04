import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/domain/domain_enums.dart';
import '../../../../core/layout/breakpoints.dart';
import '../../../../core/presentation/app_feedback.dart';
import '../../../../core/theme/web_palette.dart';
import '../../data/task_repository.dart';
import '../../domain/assignment_review.dart';
import '../bloc/manager_dashboard_cubit.dart';

Future<void> showProofReview({
  required BuildContext context,
  required PendingReviewItem item,
  required String businessId,
}) {
  final sheet = ProofReviewSheet(item: item, businessId: businessId);
  if (Breakpoints.isDesktop(context)) {
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: WebPalette.card,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
          child: sheet,
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: WebPalette.card,
    builder: (context) =>
        FractionallySizedBox(heightFactor: 0.92, child: sheet),
  );
}

class ProofReviewSheet extends StatefulWidget {
  const ProofReviewSheet({
    super.key,
    required this.item,
    required this.businessId,
    this.signProofUrl,
    this.openMap,
  });

  final PendingReviewItem item;
  final String businessId;
  final Future<String?> Function(String? stored)? signProofUrl;
  final Future<void> Function(double lat, double lng)? openMap;

  @override
  State<ProofReviewSheet> createState() => _ProofReviewSheetState();
}

class _ProofReviewSheetState extends State<ProofReviewSheet> {
  String? _photoUrl;
  String? _signatureUrl;
  bool _photoFailed = false;
  bool _signatureFailed = false;
  bool _imagesReady = false;
  bool _busy = false;
  String? _error;

  PendingReviewItem get item => widget.item;

  @override
  void initState() {
    super.initState();
    final completion = item.completion;
    final needsPhoto = completion?.photoUrl != null;
    final needsSignature = completion?.signatureUrl != null;
    if (!needsPhoto && !needsSignature) {
      _imagesReady = true;
    } else {
      _loadImages();
    }
  }

  Future<String?> _sign(String? stored) {
    final custom = widget.signProofUrl;
    if (custom != null) return custom(stored);
    return context.read<TaskRepository>().signedProofUrl(stored);
  }

  Future<void> _loadImages() async {
    final completion = item.completion;
    final photoStored = completion?.photoUrl;
    final signatureStored = completion?.signatureUrl;
    final photo = photoStored == null ? null : await _sign(photoStored);
    final signature = signatureStored == null
        ? null
        : await _sign(signatureStored);
    if (!mounted) return;
    setState(() {
      _photoUrl = photo;
      _signatureUrl = signature;
      _photoFailed = photoStored != null && photo == null;
      _signatureFailed = signatureStored != null && signature == null;
      _imagesReady = true;
    });
  }

  Future<void> _openMaps(double lat, double lng) async {
    final custom = widget.openMap;
    if (custom != null) {
      await custom(lat, lng);
      return;
    }
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '$lat,$lng',
    });
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        showAppSnackBar(
          context,
          'Could not open maps. Coordinates: $lat, $lng',
        );
      }
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context, 'Could not open maps. Coordinates: $lat, $lng');
    }
  }

  Future<void> _decide(AssignmentStatus decision, {String? reason}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.read<ManagerDashboardCubit>().review(
      businessId: widget.businessId,
      assignmentId: item.assignment.id,
      decision: decision,
      rejectionReason: reason,
    );
    if (!mounted) return;
    if (error == null) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => const _RejectReasonDialog(),
    );
    if (reason == null || !mounted) return;
    await _decide(AssignmentStatus.rejected, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    final completion = item.completion;
    final who = item.assignment.employeeName ?? 'Employee';
    final when = completion?.completedAt;
    final notes = _notesText();
    final lat = completion?.gpsLat;
    final lng = completion?.gpsLng;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Review proof',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              Text(
                item.task.title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text('Submitted by $who'),
              const SizedBox(height: 4),
              Text(
                when == null ? 'Time unavailable' : _formatWhen(when),
                style: const TextStyle(color: WebPalette.muted),
              ),
              const SizedBox(height: 16),
              const _SectionLabel('NOTES'),
              Text(notes ?? 'No notes'),
              const SizedBox(height: 16),
              const _SectionLabel('PHOTO'),
              _ProofImage(
                ready: _imagesReady,
                url: _photoUrl,
                failed: _photoFailed,
                emptyLabel: 'No photo attached',
                failedLabel: 'Could not load the photo. Reopen this review when you are online.',
              ),
              const SizedBox(height: 16),
              const _SectionLabel('SIGNATURE'),
              _ProofImage(
                ready: _imagesReady,
                url: _signatureUrl,
                failed: _signatureFailed,
                emptyLabel: 'No signature attached',
                failedLabel: 'Could not load the signature. Reopen this review when you are online.',
              ),
              const SizedBox(height: 16),
              const _SectionLabel('GPS'),
              if (lat == null || lng == null)
                const Text('No GPS proof')
              else ...[
                Text('${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}'),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _openMaps(lat, lng),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Open in maps'),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  key: const Key('review-error'),
                  style: const TextStyle(color: WebPalette.danger),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : _reject,
                  child: const Text('Reject'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _decide(AssignmentStatus.completed),
                  child: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Approve'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String? _notesText() {
    final completionNotes = item.completion?.notes?.trim();
    if (completionNotes != null && completionNotes.isNotEmpty) {
      return completionNotes;
    }
    final assignmentNotes = item.assignment.notes?.trim();
    if (assignmentNotes != null && assignmentNotes.isNotEmpty) {
      return assignmentNotes;
    }
    return null;
  }

  String _formatWhen(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$month-$day $hour:$minute';
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: WebPalette.muted,
        ),
      ),
    );
  }
}

class _ProofImage extends StatelessWidget {
  const _ProofImage({
    required this.ready,
    required this.url,
    required this.failed,
    required this.emptyLabel,
    required this.failedLabel,
  });

  final bool ready;
  final String? url;
  final bool failed;
  final String emptyLabel;
  final String failedLabel;

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const SizedBox(
        height: 48,
        child: Align(
          alignment: Alignment.centerLeft,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (url != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          url!,
          height: 180,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Text(failedLabel),
        ),
      );
    }
    return Text(failed ? failedLabel : emptyLabel);
  }
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog();

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = rejectionReasonError(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reject proof'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Tell the employee what to fix. They can resubmit after you reject.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(labelText: 'Reason', errorText: _error),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Reject proof')),
      ],
    );
  }
}
