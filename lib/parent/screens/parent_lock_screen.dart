import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/parent_security_service.dart';
import '../../features/auth/initial_session_wrapper.dart';
import '../../features/widgets/soft_surface.dart';

class ParentLockScreen extends StatefulWidget {
  final Widget childDashboard;
  final bool forcePinSetup;

  const ParentLockScreen({
    super.key,
    required this.childDashboard,
    this.forcePinSetup = false,
  });

  @override
  State<ParentLockScreen> createState() => _ParentLockScreenState();
}

class _ParentLockScreenState extends State<ParentLockScreen> {
  static const int _pinLength = 4;
  static const int _maxAttemptsBeforeCooldown = 5;

  String _enteredPin = '';
  String? _errorText;
  bool _isHardwareBioSupported = false;
  bool _biometricEnabled = true;
  bool _isSettingNewPin = false;
  bool _isAuthenticatingBio = false;
  bool _isVerifyingPin = false;
  int _failedAttempts = 0;
  DateTime? _cooldownUntil;
  String? _firstPinDraft;

  @override
  void initState() {
    super.initState();
    unawaited(_initSecurity());
  }

  Future<void> _initSecurity() async {
    final hasPin = await ParentSecurityService.hasPin();
    final bioAvailable = await ParentSecurityService.isBiometricAvailable();
    final bioEnabled = await ParentSecurityService.isBiometricEnabled();

    if (!mounted) return;
    final needSetup = widget.forcePinSetup || !hasPin;

    setState(() {
      _isHardwareBioSupported = bioAvailable;
      _biometricEnabled = bioEnabled;
      _isSettingNewPin = needSetup;
    });

    if (!needSetup && bioAvailable && bioEnabled) {
      unawaited(_triggerBiometrics());
    }
  }

  Future<void> _triggerBiometrics() async {
    if (_isAuthenticatingBio || _isSettingNewPin) return;
    setState(() {
      _isAuthenticatingBio = true;
      _errorText = null;
    });

    try {
      final ok = await ParentSecurityService.authenticateWithBiometrics();
      if (ok && mounted) {
        _openDashboard();
      }
    } catch (e, st) {
      AppLogService.error('PARENT_BIOMETRIC', e, st);
    } finally {
      if (mounted) {
        setState(() => _isAuthenticatingBio = false);
      }
    }
  }

  void _openDashboard() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => widget.childDashboard),
    );
  }

  bool _isInCooldown() {
    final until = _cooldownUntil;
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _cooldownUntil = null;
      _failedAttempts = 0;
      return false;
    }
    return true;
  }

  Future<void> _onDigitTap(String digit) async {
    if (_isVerifyingPin || _enteredPin.length >= _pinLength) return;
    if (!_isSettingNewPin && _isInCooldown()) {
      final secondsLeft =
          _cooldownUntil!.difference(DateTime.now()).inSeconds.clamp(1, 60);
      setState(() {
        _errorText = 'Слишком много попыток. Повторите через $secondsLeft сек';
      });
      return;
    }

    setState(() {
      _enteredPin += digit;
      _errorText = null;
    });

    if (_enteredPin.length < _pinLength) return;

    if (_isSettingNewPin) {
      if (_firstPinDraft == null) {
        setState(() {
          _firstPinDraft = _enteredPin;
          _enteredPin = '';
        });
        return;
      }

      if (_firstPinDraft == _enteredPin) {
        setState(() => _isVerifyingPin = true);
        try {
          await ParentSecurityService.savePin(_enteredPin);
          await ParentSecurityService.setBiometricEnabled(_biometricEnabled);
          if (mounted) _openDashboard();
        } finally {
          if (mounted) setState(() => _isVerifyingPin = false);
        }
      } else {
        setState(() {
          _firstPinDraft = null;
          _enteredPin = '';
          _errorText = 'ПИН-коды не совпали. Попробуйте снова';
        });
      }
      return;
    }

    setState(() => _isVerifyingPin = true);
    try {
      final valid = await ParentSecurityService.verifyPin(_enteredPin);
      if (!mounted) return;
      if (valid) {
        _failedAttempts = 0;
        _cooldownUntil = null;
        _openDashboard();
      } else {
        _failedAttempts += 1;
        if (_failedAttempts >= _maxAttemptsBeforeCooldown) {
          _cooldownUntil = DateTime.now().add(const Duration(seconds: 30));
          _errorText = 'Слишком много попыток. Повторите через 30 сек';
        } else {
          _errorText = 'Неверный ПИН-код';
        }
        setState(() => _enteredPin = '');
      }
    } finally {
      if (mounted) setState(() => _isVerifyingPin = false);
    }
  }

  Future<void> _confirmSwitchToPasswordLogin() async {
    final soft = AppTheme.softOf(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Вход по логину и паролю',
          style: TextStyle(color: soft.textPrimary),
        ),
        content: Text(
          'Текущий ПИН-код на устройстве будет сброшен, а сессия завершена. Продолжить?',
          style: TextStyle(color: soft.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('Отмена', style: TextStyle(color: soft.textSecondary)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Продолжить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await ParentSecurityService.clearPin(clearBackup: true);
    try {
      await FirebaseAuth.instance.signOut();
    } catch (e, st) {
      AppLogService.error('PARENT_SIGNOUT', e, st);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('saved_device_uid');
    await prefs.remove('user_type');
    await prefs.remove('user_uid');

    if (!mounted) return;
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const InitialSessionWrapper()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final title = _isSettingNewPin
        ? (_firstPinDraft == null
            ? 'Создайте ПИН-код родителя'
            : 'Повторите ПИН-код')
        : 'Вход в панель родителя';

    return Scaffold(
      backgroundColor: soft.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SoftSurface(
                radius: 24,
                padding: const EdgeInsets.all(16),
                child: Icon(
                  _isSettingNewPin
                      ? Icons.phonelink_lock_rounded
                      : Icons.lock_outline_rounded,
                  size: 36,
                  color: soft.accent,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: soft.textPrimary,
                ),
              ),
              const SizedBox(height: 22),
              SoftInsetBox(
                radius: 22,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(_pinLength, (i) {
                    final filled = i < _enteredPin.length;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled ? soft.accent : Colors.transparent,
                        border: Border.all(
                          color: filled ? soft.accent : soft.textSecondary,
                          width: 2,
                        ),
                      ),
                    );
                  }),
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.errorColor,
                  ),
                ),
              ],
              if (_isSettingNewPin && _isHardwareBioSupported) ...[
                const SizedBox(height: 16),
                SoftSurface(
                  radius: 18,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.fingerprint_rounded, color: soft.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Входить по отпечатку / Face ID',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: soft.textPrimary,
                          ),
                        ),
                      ),
                      Switch.adaptive(
                        value: _biometricEnabled,
                        activeTrackColor: soft.accent,
                        onChanged: (val) =>
                            setState(() => _biometricEnabled = val),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              _buildKeypad(soft),
              const SizedBox(height: 18),
              if (!widget.forcePinSetup)
                SoftButton(
                  radius: 16,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  onPressed: _confirmSwitchToPasswordLogin,
                  child: const Text('Войти по логину и паролю'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeypad(SoftThemeExtension soft) {
    final showBioButton =
        !_isSettingNewPin && _isHardwareBioSupported && _biometricEnabled;
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      [showBioButton ? 'BIO' : '', '0', 'DEL'],
    ];

    return Column(
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: row.map((key) {
              if (key.isEmpty) return const SizedBox(width: 72, height: 72);
              return SoftSurface(
                radius: 999,
                padding: EdgeInsets.zero,
                activeAccent: key == 'BIO' && _isAuthenticatingBio,
                onTap: () {
                  if (key == 'DEL') {
                    if (_enteredPin.isNotEmpty) {
                      setState(
                        () => _enteredPin = _enteredPin.substring(
                          0,
                          _enteredPin.length - 1,
                        ),
                      );
                    }
                  } else if (key == 'BIO') {
                    unawaited(_triggerBiometrics());
                  } else {
                    unawaited(_onDigitTap(key));
                  }
                },
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Center(
                    child: key == 'DEL'
                        ? Icon(
                            Icons.backspace_outlined,
                            color: soft.textPrimary,
                            size: 23,
                          )
                        : key == 'BIO'
                        ? Icon(
                            Icons.fingerprint_rounded,
                            size: 30,
                            color: _isAuthenticatingBio
                                ? soft.onAccent
                                : soft.accent,
                          )
                        : Text(
                            key,
                            style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w700,
                              color: soft.textPrimary,
                            ),
                          ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}