import 'package:flutter/material.dart';

class PlaceholderBusinessPage extends StatelessWidget {
  const PlaceholderBusinessPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Business')),
      body: const Center(child: Text('Business management — TODO')),
    );
  }
}
