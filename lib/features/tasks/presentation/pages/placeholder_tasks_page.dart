import 'package:flutter/material.dart';

class PlaceholderTasksPage extends StatelessWidget {
  const PlaceholderTasksPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tasks')),
      body: const Center(child: Text('Task list & completion — TODO')),
    );
  }
}
