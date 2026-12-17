import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_event.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    returnImage: false,
  );
  bool _isProcessing = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessing || !mounted) return;

    final List<Barcode> barcodes = capture.barcodes;
    for (final barcode in barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty) {
        String? targetUid;
        final uri = Uri.tryParse(raw);
        if (uri != null && uri.queryParameters.containsKey('uid')) {
          targetUid = uri.queryParameters['uid'];
        } else if (raw.length == 36 && raw.contains('-')) {
          targetUid = raw;
        }

        if (targetUid != null) {
          _isProcessing = true;
          try {
            await _scannerController.stop();
          } catch (_) {}

          if (!mounted) return;

          final authState = context.read<AuthBloc>().state;
          if (authState is Authenticated) {
            context.read<FriendsBloc>().add(SendFriendRequestByUidEvent(
              currentUserId: authState.user.uid,
              targetUid: targetUid,
            ));
            
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Processing invite...')),
            );
          }
          
          if (mounted) {
            context.pop();
          }
          return;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: MobileScanner(
        controller: _scannerController,
        onDetect: _onDetect,
        errorBuilder: (context, error) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.no_photography_outlined, size: 54, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'Camera access denied or unavailable',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error.errorDetails?.message ?? 'Please enable camera permission in device settings to scan QR codes.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

