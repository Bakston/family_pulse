import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CompanionSoundEffect {
  tap('audio/companion_tap.mp3'),
  care('audio/companion_care.mp3'),
  levelUp('audio/companion_level_up.mp3'),
  exchange('audio/companion_exchange.mp3'),
  blocked('audio/companion_blocked.mp3');

  final String assetPath;
  const CompanionSoundEffect(this.assetPath);
}

class CompanionSoundService {
  static const String _soundEnabledKey = 'companion_sound_enabled';
  static final AudioPlayer _player = AudioPlayer()
    ..setReleaseMode(ReleaseMode.stop);

  static bool? _cachedEnabled;

  static Future<bool> isSoundEnabled() async {
    if (_cachedEnabled != null) return _cachedEnabled!;
    final prefs = await SharedPreferences.getInstance();
    _cachedEnabled = prefs.getBool(_soundEnabledKey) ?? true;
    return _cachedEnabled!;
  }

  static Future<void> setSoundEnabled(bool enabled) async {
    _cachedEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_soundEnabledKey, enabled);
    if (!enabled) {
      await _player.stop();
    }
  }

  static Future<void> play(CompanionSoundEffect effect) async {
    _triggerHaptic(effect);

    final enabled = await isSoundEnabled();
    if (!enabled) return;

    try {
      await _player.stop();
      await _player.play(
        AssetSource(effect.assetPath),
        volume: 0.85,
      );
    } catch (_) {
      // Если аудиофайл ещё не добавлен в assets/audio/, тихо пропускаем
    }
  }

  static void _triggerHaptic(CompanionSoundEffect effect) {
    switch (effect) {
      case CompanionSoundEffect.tap:
        HapticFeedback.selectionClick();
        break;
      case CompanionSoundEffect.care:
        HapticFeedback.mediumImpact();
        break;
      case CompanionSoundEffect.levelUp:
        HapticFeedback.heavyImpact();
        break;
      case CompanionSoundEffect.exchange:
        HapticFeedback.lightImpact();
        break;
      case CompanionSoundEffect.blocked:
        HapticFeedback.heavyImpact();
        break;
    }
  }
}