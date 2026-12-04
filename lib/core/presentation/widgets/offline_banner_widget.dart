import 'dart:async';

import 'package:flutter/material.dart';

import '../../sync/offline_sync_service.dart';

class OfflineBannerWidget extends StatefulWidget {
  const OfflineBannerWidget({super.key, required this.syncService});

  final OfflineSyncService syncService;

  @override
  State<OfflineBannerWidget> createState() => _OfflineBannerWidgetState();
}

class _OfflineBannerWidgetState extends State<OfflineBannerWidget> {
  Timer? _timer;
  bool _online = true;
  int _pending = 0;
  int _failed = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final online = await widget.syncService.isOnline();
    final pending = await widget.syncService.countQueuedCompletions();
    final failed = await widget.syncService.countFailedCompletions();
    if (!mounted) return;
    setState(() {
      _online = online;
      _pending = pending;
      _failed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_online && _pending == 0 && _failed == 0) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;
    final background = _online
        ? colorScheme.tertiaryContainer
        : colorScheme.errorContainer;
    final foreground = _online
        ? colorScheme.onTertiaryContainer
        : colorScheme.onErrorContainer;

    final waiting = _pending + _failed;
    final message = !_online
        ? 'Offline — $waiting proof(s) will sync when you are back online'
        : _failed > 0
        ? 'Sync issues: $_failed failed, $_pending pending'
        : 'Syncing $_pending queued proof(s)...';

    return Material(
      color: background,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(
                _online
                    ? Icons.cloud_upload_outlined
                    : Icons.cloud_off_outlined,
                color: foreground,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (_online && (_pending > 0 || _failed > 0))
                TextButton(
                  onPressed: () => widget.syncService.syncPendingCompletions(),
                  child: const Text('Retry now'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
