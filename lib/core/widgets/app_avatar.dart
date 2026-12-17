import 'dart:async';
import 'package:flutter/material.dart';
import '../events/app_events.dart';
import '../utils/image_utils.dart';

/// A robust avatar widget that displays user profile pictures with local offline caching,
/// and gracefully falls back to initials or icon on offline image errors.
/// Automatically retries and updates when connectivity is restored or avatar is cached.
class AppAvatar extends StatefulWidget {
  final String? photoUrl;
  final String name;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double? fontSize;
  final BoxBorder? border;

  const AppAvatar({
    super.key,
    required this.photoUrl,
    required this.name,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
    this.fontSize,
    this.border,
  });

  @override
  State<AppAvatar> createState() => _AppAvatarState();
}

class _AppAvatarState extends State<AppAvatar> {
  bool _hasError = false;
  StreamSubscription<ConnectivityRestoredEvent>? _connectivitySub;
  StreamSubscription<AvatarUpdatedEvent>? _avatarSub;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    _connectivitySub = AppEventBus.on<ConnectivityRestoredEvent>().listen((_) {
      if (mounted && _hasError) {
        setState(() => _hasError = false);
      }
    });
    _avatarSub = AppEventBus.on<AvatarUpdatedEvent>().listen((_) {
      if (mounted) {
        setState(() => _hasError = false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant AppAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoUrl != widget.photoUrl) {
      _hasError = false;
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _avatarSub?.cancel();
    _retryTimer?.cancel();
    super.dispose();
  }

  void _onImageError() {
    if (!mounted) return;
    setState(() => _hasError = true);
    _retryTimer?.cancel();
    // Automatically retry in 4 seconds so that reconnecting Wi-Fi re-attempts image load seamlessly
    _retryTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _hasError) {
        setState(() => _hasError = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = widget.backgroundColor ?? theme.colorScheme.primaryContainer;
    final fgColor = widget.foregroundColor ?? theme.colorScheme.onPrimaryContainer;
    final hasValidUrl = widget.photoUrl != null && widget.photoUrl!.trim().isNotEmpty;
    final provider = (!_hasError && hasValidUrl)
        ? getAvatarProvider(widget.photoUrl)
        : null;

    final initial = widget.name.trim().isNotEmpty
        ? widget.name.trim()[0].toUpperCase()
        : '';

    Widget avatarWidget = CircleAvatar(
      radius: widget.radius,
      backgroundColor: bgColor,
      backgroundImage: provider,
      onBackgroundImageError: provider != null
          ? (exception, stackTrace) => _onImageError()
          : null,
      child: (provider == null || _hasError)
          ? (initial.isNotEmpty
              ? Text(
                  initial,
                  style: TextStyle(
                    fontSize: widget.fontSize ?? (widget.radius * 0.82),
                    fontWeight: FontWeight.bold,
                    color: fgColor,
                  ),
                )
              : Icon(Icons.person, size: widget.radius * 1.1, color: fgColor))
          : null,
    );

    if (widget.border != null) {
      avatarWidget = Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: widget.border,
        ),
        child: avatarWidget,
      );
    }

    return avatarWidget;
  }
}
