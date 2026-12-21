import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/services/github_update_service.dart';

class UserAvatarWidget extends StatefulWidget {
  final String? avatarBase64;
  final double radius;
  final IconData fallbackIcon;
  final Color fallbackBackgroundColor;
  final Color fallbackIconColor;
  final double borderWidth;
  final Color borderColor;
  final bool showShadow;
  final ValueNotifier<UpdateActivityState>? updateNotifier;

  const UserAvatarWidget({
    super.key,
    required this.avatarBase64,
    this.radius = 20,
    this.fallbackIcon = Icons.person,
    this.fallbackBackgroundColor = Colors.blue,
    this.fallbackIconColor = Colors.white,
    this.borderWidth = 0,
    this.borderColor = Colors.white,
    this.showShadow = true,
    this.updateNotifier,
  });

  @override
  State<UserAvatarWidget> createState() => _UserAvatarWidgetState();
}

class _UserAvatarWidgetState extends State<UserAvatarWidget> {
  Uint8List? _cachedBytes;
  String? _lastRaw;
  bool _isNetwork = false;
  bool _memoryImageFailed = false;

  @override
  void initState() {
    super.initState();
    _decodeImage();
  }

  @override
  void didUpdateWidget(covariant UserAvatarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatarBase64 != widget.avatarBase64) {
      _decodeImage();
    }
  }

  void _decodeImage() {
    _memoryImageFailed = false;
    final raw = widget.avatarBase64?.trim() ?? '';
    if (raw.isEmpty) {
      _cachedBytes = null;
      _lastRaw = null;
      _isNetwork = false;
      return;
    }
    if (raw == _lastRaw) return;

    _lastRaw = raw;
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      _isNetwork = true;
      _cachedBytes = null;
      return;
    }

    _isNetwork = false;
    try {
      final cleanBase64 = (raw.contains(',') ? raw.split(',').last : raw).trim();
      if (cleanBase64.isEmpty) {
        _cachedBytes = null;
        return;
      }
      _cachedBytes = base64Decode(cleanBase64);
    } catch (e) {
      debugPrint('Ошибка декодирования Base64 аватарки: $e');
      _cachedBytes = null;
    }
  }

  Widget _buildFallbackCircle() {
    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: widget.fallbackBackgroundColor,
      child: Icon(
        widget.fallbackIcon,
        size: widget.radius * 1.1,
        color: widget.fallbackIconColor,
      ),
    );
  }

  Widget _buildBaseAvatar() {
    if (_isNetwork && _lastRaw != null) {
      return ClipOval(
        child: Image.network(
          _lastRaw!,
          width: widget.radius * 2,
          height: widget.radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildFallbackCircle(),
        ),
      );
    }

    if (_cachedBytes != null && !_memoryImageFailed) {
      return ClipOval(
        child: Image.memory(
          _cachedBytes!,
          width: widget.radius * 2,
          height: widget.radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_memoryImageFailed) {
                setState(() => _memoryImageFailed = true);
              }
            });
            return _buildFallbackCircle();
          },
        ),
      );
    }

    return _buildFallbackCircle();
  }

  Widget _buildStaticAvatar() {
    final avatar = _buildBaseAvatar();

    if (widget.borderWidth > 0) {
      return Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: widget.borderColor,
            width: widget.borderWidth,
          ),
          boxShadow: widget.showShadow
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: avatar,
      );
    }

    return avatar;
  }

  @override
  Widget build(BuildContext context) {
    final notifier = widget.updateNotifier;
    if (notifier == null) {
      return _buildStaticAvatar();
    }

    final size = ((widget.radius + widget.borderWidth) * 2).clamp(24.0, 240.0);
    final innerSize = (size - 6).clamp(12.0, size);

    return ValueListenableBuilder<UpdateActivityState>(
      valueListenable: notifier,
      builder: (context, state, _) {
        if (state.stage == UpdateActivityStage.idle) {
          return _buildStaticAvatar();
        }

        final isDownloading = state.stage == UpdateActivityStage.downloading;
        final rawProgress = state.progress ?? (isDownloading ? 0.0 : 1.0);
        final clampedProgress =
            rawProgress.isFinite ? rawProgress.clamp(0.0, 1.0) : 0.0;

        final ringColor =
            isDownloading ? Colors.blue.shade500 : Colors.green.shade600;
        final bgColor = isDownloading
            ? Colors.blue.shade700.withValues(alpha: 0.92)
            : Colors.green.shade700.withValues(alpha: 0.92);
        final icon = isDownloading
            ? Icons.download_rounded
            : Icons.system_update_rounded;

        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: size,
                height: size,
                child: CircularProgressIndicator(
                  value: clampedProgress,
                  strokeWidth: 3.0,
                  color: ringColor,
                  backgroundColor: ringColor.withValues(alpha: 0.22),
                ),
              ),
              ClipOval(
                child: Container(
                  width: innerSize,
                  height: innerSize,
                  color: bgColor,
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    color: Colors.white,
                    size: innerSize * 0.48,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}