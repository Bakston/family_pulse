import 'dart:convert';

import '../../features/widgets/family_calendar_widget.dart';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/parent_security_service.dart';
import '../../features/auth/initial_session_wrapper.dart';
import '../../features/widgets/soft_surface.dart';

class ParentProfileScreen extends StatefulWidget {
  const ParentProfileScreen({super.key});

  @override
  State<ParentProfileScreen> createState() => _ParentProfileScreenState();
}

class _ParentProfileScreenState extends State<ParentProfileScreen> {
  static const List<String> _availableRoles = ['Мама', 'Папа'];

  String _uid = '';
  String _name = '';
  String _role = 'Папа';
  String _birthDate = '';
  String _login = '';
  String _password = '';
  String _savedDbPassword = '';
  String _pin = '';
  String _avatarHash = '';

  bool _isBioSupported = false;
  bool _isBioEnabled = true;
  bool _obscurePassword = true;
  bool _obscurePin = true;

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = (prefs.getString('user_uid') ?? '').trim();

    String name = prefs.getString('user_name') ?? '';
    String role = prefs.getString('user_role') ?? 'Папа';
    String birthDate = prefs.getString('user_birth_date') ?? '';
    String avatarHash = prefs.getString('user_avatar_hash') ?? '';
    String login = '';
    String password = '';
    String pin =
        prefs.getString('parent_security_pin') ??
        prefs.getString('saved_device_pin') ??
        '';

    if (uid.isNotEmpty) {
      try {
        final snapshot = await FirebaseDatabase.instance
            .ref('users/$uid')
            .get();
        final rawValue = snapshot.value;
        if (snapshot.exists && rawValue is Map) {
          final data = Map<dynamic, dynamic>.from(rawValue);
          name = data['name']?.toString() ?? name;
          role = data['familyRole']?.toString() ?? role;
          birthDate = data['birthDate']?.toString() ?? birthDate;
          login = data['login']?.toString() ?? '';
          password = data['password']?.toString() ?? '';
          avatarHash = data['avatarHash']?.toString() ?? avatarHash;
          final dbPin = data['pin']?.toString().trim() ?? '';
          if (dbPin.isNotEmpty) {
            pin = dbPin;
          }
        }
      } catch (e, st) {
        AppLogService.error('PROFILE_LOAD', 'Ошибка загрузки профиля: $e', st);
      }
    }

    if (RegExp(r'^\d{4}$').hasMatch(pin)) {
      await ParentSecurityService.savePin(pin);
    }

    final bioSupported = await ParentSecurityService.isBiometricAvailable();
    final bioEnabled = await ParentSecurityService.isBiometricEnabled();

    if (!mounted) return;
    setState(() {
      _uid = uid;
      _name = name;
      _role = _availableRoles.contains(role) ? role : 'Папа';
      _birthDate = birthDate;
      _login = login;
      _password = password;
      _savedDbPassword = password;
      _pin = pin;
      _avatarHash = avatarHash;
      _isBioSupported = bioSupported;
      _isBioEnabled = bioEnabled;
      _isLoading = false;
    });
  }

  Future<void> _saveProfile() async {
    if (_uid.isEmpty) return;

    final cleanPin = _pin.trim();
    if (cleanPin.isNotEmpty && !RegExp(r'^\d{4}$').hasMatch(cleanPin)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ПИН-код должен состоять ровно из 4 цифр'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final cleanName = _name.trim();
      final cleanLogin = _login.trim();
      final cleanPassword = _password.trim();

      final updateMap = <String, dynamic>{
        'name': cleanName,
        'familyRole': _role,
        'birthDate': _birthDate,
        'login': cleanLogin,
        'password': cleanPassword,
        'avatarHash': _avatarHash,
        'pin': cleanPin.isNotEmpty ? cleanPin : null,
      };

      await FirebaseDatabase.instance.ref('users/$_uid').update(updateMap);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', cleanName);
      await prefs.setString('user_role', _role);
      await prefs.setString('user_birth_date', _birthDate);
      await prefs.setString('user_avatar_hash', _avatarHash);
      await prefs.setString('saved_device_uid', _uid);

      if (cleanPin.isNotEmpty) {
        await prefs.setString('saved_device_pin', cleanPin);
        await ParentSecurityService.savePin(cleanPin);
      } else {
        await prefs.remove('saved_device_pin');
        await ParentSecurityService.clearPin(clearBackup: true);
      }

      await ParentSecurityService.setBiometricEnabled(_isBioEnabled);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Данные профиля успешно сохранены')),
      );
      Navigator.pop(context);
    } catch (e, st) {
      AppLogService.error('PROFILE_SAVE', 'Ошибка сохранения профиля: $e', st);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка сохранения: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _confirmDeleteProfileWithPassword() {
    final confirmController = TextEditingController();
    final bool hasPassword = _savedDbPassword.isNotEmpty;
    final soft = AppTheme.softOf(context);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppTheme.errorColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Удаление профиля',
                style: TextStyle(color: soft.textPrimary),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hasPassword
                  ? 'Это действие необратимо удалит ваш аккаунт из базы данных. Для подтверждения введите пароль от аккаунта:'
                  : 'Пароль аккаунта ещё не задан. Для подтверждения удаления введите слово УДАЛИТЬ:',
              style: TextStyle(color: soft.textSecondary),
            ),
            const SizedBox(height: 14),
            SoftInsetBox(
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextField(
                controller: confirmController,
                autofocus: true,
                obscureText: hasPassword,
                style: TextStyle(color: soft.textPrimary),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  labelText: hasPassword
                      ? 'Пароль аккаунта'
                      : 'Введите УДАЛИТЬ',
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Отмена', style: TextStyle(color: soft.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final entered = confirmController.text.trim();
              if (hasPassword) {
                if (entered != _savedDbPassword) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Неверный пароль!')),
                  );
                  return;
                }
              } else if (entered.toUpperCase() != 'УДАЛИТЬ') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Введите слово УДАЛИТЬ для подтверждения'),
                  ),
                );
                return;
              }

              Navigator.pop(dialogContext);
              _performDeleteProfile();
            },
            child: const Text('Удалить навсегда'),
          ),
        ],
      ),
    ).whenComplete(confirmController.dispose);
  }

  Future<void> _performDeleteProfile() async {
    setState(() => _isSaving = true);
    final prefs = await SharedPreferences.getInstance();

    try {
      if (_uid.isNotEmpty) {
        final db = FirebaseDatabase.instance.ref();
        final userSnapshot = await db.child('users/$_uid').get();
        final rawUser = userSnapshot.value;
        if (userSnapshot.exists && rawUser is Map) {
          final userData = Map<dynamic, dynamic>.from(rawUser);
          final linkedParentUid = userData['linkedParent']?.toString() ?? '';
          if (linkedParentUid.isNotEmpty) {
            await db.child('users/$linkedParentUid/linkedParent').remove();
          }
        }

        await db.child('users/$_uid').remove();
        await prefs.remove('parent_profile_ready_$_uid');
      }

      await ParentSecurityService.clearPin(clearBackup: true);
      await prefs.remove('user_type');
      await prefs.remove('user_uid');
      await prefs.remove('user_name');
      await prefs.remove('user_role');
      await prefs.remove('user_birth_date');
      await prefs.remove('user_avatar_hash');
      await prefs.remove('saved_device_uid');
      await prefs.remove('saved_device_pin');

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const InitialSessionWrapper()),
        (route) => false,
      );
    } catch (e, st) {
      AppLogService.error('PROFILE_DELETE', 'Ошибка удаления профиля: $e', st);
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось удалить профиль: $e')));
    }
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final initial =
        _parseBirthDate(_birthDate) ?? DateTime(now.year - 30, 1, 1);
    final picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1940),
      lastDate: DateTime(now.year - 14),
      title: 'Дата рождения',
    );
    if (picked == null || !mounted) return;
    final dd = picked.day.toString().padLeft(2, '0');
    final mm = picked.month.toString().padLeft(2, '0');
    setState(() => _birthDate = '$dd.$mm.${picked.year}');
  }

  DateTime? _parseBirthDate(String raw) {
    final parts = raw.trim().split('.');
    if (parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    return DateTime(y, m, d);
  }

  Future<void> _editTextDialog({
    required String title,
    required String initialValue,
    required ValueChanged<String> onApply,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    bool obscureText = false,
  }) async {
    final soft = AppTheme.softOf(context);
    final controller = TextEditingController(text: initialValue);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: TextStyle(color: soft.textPrimary)),
        content: SoftInsetBox(
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            obscureText: obscureText,
            style: TextStyle(color: soft.textPrimary),
            decoration: const InputDecoration(border: InputBorder.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Отмена', style: TextStyle(color: soft.textSecondary)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Применить'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) {
      onApply(result);
    }
  }

  Future<void> _editAvatarDialog() async {
    final soft = AppTheme.softOf(context);
    final controller = TextEditingController(text: _avatarHash);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: soft.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Аватар (base64)',
          style: TextStyle(color: soft.textPrimary),
        ),
        content: SoftInsetBox(
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            controller: controller,
            maxLines: 4,
            style: TextStyle(color: soft.textPrimary, fontSize: 12),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: 'Вставьте base64 или оставьте пустым',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, ''),
            child: Text(
              'Сбросить',
              style: TextStyle(color: soft.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Отмена', style: TextStyle(color: soft.textSecondary)),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) {
      setState(() => _avatarHash = result);
    }
  }

  Uint8List? _decodeAvatarBytes(String raw) {
    if (raw.trim().isEmpty) return null;
    try {
      final cleaned = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(cleaned.trim());
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final avatarBytes = _decodeAvatarBytes(_avatarHash);
    final displayName = _name.trim().isEmpty ? 'Родитель' : _name.trim();
    final displayBirthDate = _birthDate.trim().isEmpty
        ? 'Не указана'
        : _birthDate.trim();

    return Scaffold(
      backgroundColor: soft.background,
      body: SafeArea(
        child: _isLoading
            ? Center(child: CircularProgressIndicator(color: soft.accent))
            : Column(
                children: [
                  const _TopProfileBar(title: 'Профиль'),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _IdentityPanel(
                            name: displayName,
                            role: _role,
                            birthDate: displayBirthDate,
                            avatarBytes: avatarBytes,
                            onAvatarTap: _editAvatarDialog,
                          ),
                          const SizedBox(height: 10),
                          _SettingsPanel(
                            name: _name,
                            role: _role,
                            availableRoles: _availableRoles,
                            birthDate: _birthDate,
                            login: _login,
                            password: _password,
                            obscurePassword: _obscurePassword,
                            pin: _pin,
                            obscurePin: _obscurePin,
                            showBiometricToggle: _isBioSupported,
                            biometricValue: _isBioEnabled,
                            onNameTap: () => _editTextDialog(
                              title: 'Имя',
                              initialValue: _name,
                              onApply: (v) => setState(() => _name = v),
                            ),
                            onRoleChanged: (role) =>
                                setState(() => _role = role),
                            onBirthDateTap: _pickBirthDate,
                            onLoginTap: () => _editTextDialog(
                              title: 'Логин',
                              initialValue: _login,
                              keyboardType: TextInputType.emailAddress,
                              onApply: (v) => setState(() => _login = v),
                            ),
                            onPasswordTap: () => _editTextDialog(
                              title: 'Пароль',
                              initialValue: _password,
                              obscureText: _obscurePassword,
                              onApply: (v) => setState(() => _password = v),
                            ),
                            onToggleObscurePassword: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            onPinTap: () => _editTextDialog(
                              title: 'ПИН-код (4 цифры)',
                              initialValue: _pin,
                              keyboardType: TextInputType.number,
                              obscureText: _obscurePin,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(4),
                              ],
                              onApply: (v) => setState(() => _pin = v),
                            ),
                            onToggleObscurePin: () =>
                                setState(() => _obscurePin = !_obscurePin),
                            onBiometricChanged: (v) =>
                                setState(() => _isBioEnabled = v),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: SoftButton(
                                  radius: 16,
                                  onPressed: _isSaving
                                      ? null
                                      : () => Navigator.pop(context),
                                  child: const Center(child: Text('Закрыть')),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SoftButton(
                                  filled: true,
                                  radius: 16,
                                  onPressed: _isSaving ? null : _saveProfile,
                                  child: Center(
                                    child: _isSaving
                                        ? SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                              color: soft.onAccent,
                                            ),
                                          )
                                        : const Text('Сохранить'),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          TextButton.icon(
                            onPressed: _isSaving
                                ? null
                                : _confirmDeleteProfileWithPassword,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Удалить профиль'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.errorColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _TopProfileBar extends StatelessWidget {
  final String title;

  const _TopProfileBar({required this.title});

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(
        title,
        style: TextStyle(
          color: soft.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _IdentityPanel extends StatelessWidget {
  final String name;
  final String role;
  final String birthDate;
  final Uint8List? avatarBytes;
  final VoidCallback onAvatarTap;

  const _IdentityPanel({
    required this.name,
    required this.role,
    required this.birthDate,
    required this.avatarBytes,
    required this.onAvatarTap,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return SoftSurface(
      radius: 20,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          GestureDetector(
            onTap: onAvatarTap,
            child: Stack(
              children: [
                SoftAvatarRing(
                  size: 60,
                  online: true,
                  child: avatarBytes != null
                      ? Image.memory(avatarBytes!, fit: BoxFit.cover)
                      : Icon(
                          Icons.person_rounded,
                          size: 30,
                          color: soft.accent,
                        ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: soft.accent,
                    ),
                    child: Icon(
                      Icons.edit_rounded,
                      size: 11,
                      color: soft.onAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: soft.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      Icons.family_restroom_rounded,
                      size: 15,
                      color: soft.accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      role,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: soft.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      Icons.cake_outlined,
                      size: 15,
                      color: soft.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      birthDate,
                      style: TextStyle(fontSize: 13, color: soft.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsPanel extends StatelessWidget {
  final String name;
  final String role;
  final List<String> availableRoles;
  final String birthDate;
  final String login;
  final String password;
  final bool obscurePassword;
  final String pin;
  final bool obscurePin;
  final bool showBiometricToggle;
  final bool biometricValue;
  final VoidCallback onNameTap;
  final ValueChanged<String> onRoleChanged;
  final VoidCallback onBirthDateTap;
  final VoidCallback onLoginTap;
  final VoidCallback onPasswordTap;
  final VoidCallback onToggleObscurePassword;
  final VoidCallback onPinTap;
  final VoidCallback onToggleObscurePin;
  final ValueChanged<bool> onBiometricChanged;

  const _SettingsPanel({
    required this.name,
    required this.role,
    required this.availableRoles,
    required this.birthDate,
    required this.login,
    required this.password,
    required this.obscurePassword,
    required this.pin,
    required this.obscurePin,
    required this.showBiometricToggle,
    required this.biometricValue,
    required this.onNameTap,
    required this.onRoleChanged,
    required this.onBirthDateTap,
    required this.onLoginTap,
    required this.onPasswordTap,
    required this.onToggleObscurePassword,
    required this.onPinTap,
    required this.onToggleObscurePin,
    required this.onBiometricChanged,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);
    final maskedPassword = password.isEmpty
        ? 'Не задан'
        : (obscurePassword ? '•' * password.length.clamp(4, 12) : password);
    final maskedPin = pin.isEmpty
        ? 'Не задан'
        : (obscurePin ? '•' * pin.length : pin);

    return SoftSurface(
      radius: 20,
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        children: [
          _SettingRow(
            icon: Icons.badge_outlined,
            label: 'Имя',
            value: name.trim().isEmpty ? 'Указать' : name.trim(),
            onTap: onNameTap,
          ),
          _Divider(soft: soft),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                Icon(Icons.wc_rounded, size: 20, color: soft.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Роль',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: soft.textPrimary,
                    ),
                  ),
                ),
                Row(
                  children: availableRoles.map((item) {
                    final selected = item == role;
                    return Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: SoftSurface(
                        radius: 12,
                        activeAccent: selected,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        onTap: () => onRoleChanged(item),
                        child: Text(
                          item,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: selected ? soft.onAccent : soft.textPrimary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          _Divider(soft: soft),
          _SettingRow(
            icon: Icons.calendar_today_rounded,
            label: 'Дата рождения',
            value: birthDate.trim().isEmpty ? 'Выбрать' : birthDate.trim(),
            onTap: onBirthDateTap,
          ),
          _Divider(soft: soft),
          _SettingRow(
            icon: Icons.alternate_email_rounded,
            label: 'Логин',
            value: login.trim().isEmpty ? 'Не задан' : login.trim(),
            onTap: onLoginTap,
          ),
          _Divider(soft: soft),
          _SettingRow(
            icon: Icons.lock_outline_rounded,
            label: 'Пароль',
            value: maskedPassword,
            onTap: onPasswordTap,
            trailing: password.isEmpty
                ? null
                : IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      obscurePassword
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 19,
                      color: soft.textSecondary,
                    ),
                    onPressed: onToggleObscurePassword,
                  ),
          ),
          _Divider(soft: soft),
          _SettingRow(
            icon: Icons.pin_rounded,
            label: 'ПИН-код',
            value: maskedPin,
            onTap: onPinTap,
            trailing: pin.isEmpty
                ? null
                : IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      obscurePin
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 19,
                      color: soft.textSecondary,
                    ),
                    onPressed: onToggleObscurePin,
                  ),
          ),
          if (showBiometricToggle) ...[
            _Divider(soft: soft),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.fingerprint_rounded, size: 20, color: soft.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Вход по биометрии',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: soft.textPrimary,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: FittedBox(
                      child: Switch.adaptive(
                        value: biometricValue,
                        activeTrackColor: soft.accent,
                        onChanged: onBiometricChanged,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final Widget? trailing;

  const _SettingRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(icon, size: 20, color: soft.accent),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: soft.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: soft.textSecondary),
                ),
              ),
              ?trailing,
              Icon(
                Icons.chevron_right_rounded,
                color: soft.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  final SoftThemeExtension soft;

  const _Divider({required this.soft});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Divider(
        height: 1,
        color: soft.shadowDark.withValues(alpha: soft.isDark ? 0.45 : 0.22),
      ),
    );
  }
}