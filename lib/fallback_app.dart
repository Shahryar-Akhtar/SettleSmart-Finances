import 'package:flutter/material.dart';

class FallbackApp extends StatelessWidget {
  final Object error;
  final StackTrace stack;
  const FallbackApp(this.error, this.stack, {super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.red.shade900,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Startup Crash', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                Text(error.toString(), style: const TextStyle(color: Colors.white, fontFamily: 'monospace')),
                const SizedBox(height: 16),
                Text(stack.toString(), style: const TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'monospace')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
