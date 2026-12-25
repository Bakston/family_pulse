import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/github_update_service.dart';
import 'soft_surface.dart';

class UserAvatarWidget extends StatefulWidget {
  final String? avatarBase64;
  final double radius;
  final IconData fallbackIcon;
  final Color? fallbackBackgroundColor;
  final Color? fallbackIconColor;
  final double borderWidth;
  final Color? borderColor;
  final bool showShadow;
  final String role;
  final String gender;
  final ValueNotifier<UpdateActivityState>? updateNotifier;

  const UserAvatarWidget({
    super.key,
    required this.avatarBase64,
    this.radius = 20,
    this.fallbackIcon = Icons.person,
    this.fallbackBackgroundColor,
    this.fallbackIconColor,
    this.borderWidth = 0,
    this.borderColor,
    this.showShadow = true,
    this.role = 'parent',
    this.gender = 'boy',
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
    } catch (e, st) {
      AppLogService.error('AVATAR_DECODE', 'Ошибка декодирования Base64: $e', st);
      _cachedBytes = null;
    }
  }

  Widget _buildFallbackCircle(SoftThemeExtension soft) {
    final bg = widget.fallbackBackgroundColor ?? soft.panelSurface;
    final fg = widget.fallbackIconColor ?? soft.accent;
    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: bg,
      child: Icon(
        widget.fallbackIcon,
        size: widget.radius * 1.1,
        color: fg,
      ),
    );
  }

  Widget _buildBaseAvatar(SoftThemeExtension soft) {
    if (_isNetwork && _lastRaw != null) {
      return ClipOval(
        child: Image.network(
          _lastRaw!,
          width: widget.radius * 2,
          height: widget.radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildFallbackCircle(soft),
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
            if (!_memoryImageFailed) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && !_memoryImageFailed) {
                  setState(() => _memoryImageFailed = true);
                }
              });
            }
            return _buildFallbackCircle(soft);
          },
        ),
      );
    }

    return _buildFallbackCircle(soft);
  }

  Widget _buildStaticAvatar(SoftThemeExtension soft) {
    final avatar = _buildBaseAvatar(soft);

    if (widget.borderWidth > 0) {
      final effectiveBorder = widget.borderColor ?? soft.border;
      return Container(
        padding: EdgeInsets.all(widget.borderWidth),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: soft.surface,
          border: Border.all(color: effectiveBorder, width: 1.5),
          boxShadow: widget.showShadow
              ? soft.outsetShadows(blur: 10, offset: 4, strength: 0.75)
              : null,
        ),
        child: avatar,
      );
    }

    if (widget.showShadow) {
      return SoftAvatarRing(
        size: widget.radius * 2 + 4,
        role: widget.role,
        gender: widget.gender,
        child: avatar,
      );
    }

    return avatar;
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(
      context,
      role: widget.role,
      gender: widget.gender,
    );
    final notifier = widget.updateNotifier;
    if (notifier == null) {
      return _buildStaticAvatar(soft);
    }

    final size = ((widget.radius + widget.borderWidth) * 2).clamp(24.0, 240.0);
    final innerSize = (size - 6).clamp(12.0, size);

    return ValueListenableBuilder<UpdateActivityState>(
      valueListenable: notifier,
      builder: (context, state, _) {
        if (!state.isActive) {
          return _buildStaticAvatar(soft);
        }

        final isDownloading = state.isDownloading;
        final rawProgress = state.progress ?? (isDownloading ? 0.0 : 1.0);
        final clampedProgress =
            rawProgress.isFinite ? rawProgress.clamp(0.0, 1.0) : 0.0;

        final ringColor =
            isDownloading ? soft.accent : AppTheme.successColor;
        final bgColor = ringColor.withValues(alpha: 0.92);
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
                    color: soft.onAccent,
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