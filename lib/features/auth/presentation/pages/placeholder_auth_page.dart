import 'package:flutter/material.dart';

class PlaceholderAuthPage extends StatelessWidget {
  const PlaceholderAuthPage({super.key, this.inviteToken});

  final String? inviteToken;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Auth / Invite')),
      body: Center(
        child: Text(
          inviteToken == null
              ? 'Auth flow — TODO'
              : 'Invite token: $inviteToken — TODO accept invite',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
