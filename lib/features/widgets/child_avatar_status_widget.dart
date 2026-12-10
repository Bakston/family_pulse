import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';

enum ChildUpdatePhase {
  idle,
  downloading,
  installing,
}

class ChildAvatarUpdateState {
  final ChildUpdatePhase phase;
  final double? progress; // 0.0 .. 1.0, null = indeterminate

  const ChildAvatarUpdateState({
    this.phase = ChildUpdatePhase.idle,
    this.progress,
  });

  static const idleState = ChildAvatarUpdateState(phase: ChildUpdatePhase.idle);

  ChildAvatarUpdateState copyWith({
    ChildUpdatePhase? phase,
    double? progress,
    bool clearProgress = false,
  }) {
    return ChildAvatarUpdateState(
      phase: phase ?? this.phase,
      progress: clearProgress ? null : (progress ?? this.progress),
    );
  }
}

/// Глобальный контроллер состояния обновления для аватарки ребёнка.
class ChildAvatarUpdateController {
  ChildAvatarUpdateController._();

  static final ValueNotifier<ChildAvatarUpdateState> notifier =
      ValueNotifier<ChildAvatarUpdateState>(ChildAvatarUpdateState.idleState);

  static void setDownloading({double? progress}) {
    notifier.value = ChildAvatarUpdateState(
      phase: ChildUpdatePhase.downloading,
      progress: progress?.clamp(0.0, 1.0),
    );
  }

  static void setInstalling({double? progress}) {
    notifier.value = ChildAvatarUpdateState(
      phase: ChildUpdatePhase.installing,
      progress: progress?.clamp(0.0, 1.0),
    );
  }

  static void reset() {
    notifier.value = ChildAvatarUpdateState.idleState;
  }
}

class ChildAvatarStatusWidget extends StatelessWidget {
  final String childName;
  final String childGender;
  final String? childAvatarUrl;
  final double size;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;
  final ValueNotifier<ChildAvatarUpdateState>? updateNotifier;

  const ChildAvatarStatusWidget({
    super.key,
    required this.childName,
    this.childGender = 'boy',
    this.childAvatarUrl,
    this.size = 48,
    this.onLongPress,
    this.onTap,
    this.updateNotifier,
  });

  Widget _buildAvatarContent(BuildContext context, ChildUpdatePhase phase) {
    if (phase == ChildUpdatePhase.downloading) {
      return Container(
        color: Colors.blue.shade700.withValues(alpha: 0.92),
        alignment: Alignment.center,
        child: Icon(
          Icons.download_rounded,
          color: Colors.white,
          size: size * 0.44,
        ),
      );
    }

    if (phase == ChildUpdatePhase.installing) {
      return Container(
        color: Colors.green.shade700.withValues(alpha: 0.92),
        alignment: Alignment.center,
        child: Icon(
          Icons.system_update_rounded,
          color: Colors.white,
          size: size * 0.44,
        ),
      );
    }

    final raw = (childAvatarUrl ?? '').trim();
    if (raw.isNotEmpty) {
      if (raw.startsWith('http://') || raw.startsWith('https://')) {
        return Image.network(
          raw,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildFallbackAvatar(),
        );
      }
      try {
        final cleanBase64 = raw.contains(',') ? raw.split(',').last : raw;
        final Uint8List bytes = base64Decode(cleanBase64);
        if (bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _buildFallbackAvatar(),
          );
        }
      } catch (_) {}
    }

    return _buildFallbackAvatar();
  }

  Widget _buildFallbackAvatar() {
    final isGirl = childGender.toLowerCase() == 'girl';
    final letter = childName.trim().isNotEmpty
        ? childName.trim().characters.first.toUpperCase()
        : '?';

    return Container(
      color: isGirl ? Colors.pink.shade400 : Colors.blueGrey.shade700,
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: size * 0.38,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listenable = updateNotifier ?? ChildAvatarUpdateController.notifier;

    return ValueListenableBuilder<ChildAvatarUpdateState>(
      valueListenable: listenable,
      builder: (context, state, _) {
        final isActiveUpdate = state.phase != ChildUpdatePhase.idle;
        final ringColor = switch (state.phase) {
          ChildUpdatePhase.idle => Colors.blue.shade600,
          ChildUpdatePhase.downloading => Colors.blue.shade500,
          ChildUpdatePhase.installing => Colors.green.shade600,
        };

        final trackColor = isActiveUpdate
            ? ringColor.withValues(alpha: 0.22)
            : Colors.transparent;

        final double? indicatorValue = switch (state.phase) {
          ChildUpdatePhase.idle => 1.0,
          ChildUpdatePhase.downloading => state.progress,
          ChildUpdatePhase.installing => state.progress ?? 1.0,
        };

        final innerSize = size - 6;

        return GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: size,
                  height: size,
                  child: CircularProgressIndicator(
                    value: indicatorValue,
                    strokeWidth: 3.0,
                    color: ringColor,
                    backgroundColor: trackColor,
                  ),
                ),
                ClipOval(
                  child: SizedBox(
                    width: innerSize,
                    height: innerSize,
                    child: _buildAvatarContent(context, state.phase),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}