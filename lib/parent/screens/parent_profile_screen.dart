import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/parent_security_service.dart';
import '../../features/auth/initial_session_wrapper.dart';
import '../../features/widgets/profile_editor_card.dart';

class ParentProfileScreen extends StatefulWidget {
  const ParentProfileScreen({super.key});

  @override
  State<ParentProfileScreen> createState() => _ParentProfileScreenState();
}

class _ParentProfileScreenState extends State<ParentProfileScreen> {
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
    String pin = prefs.getString('parent_security_pin') ??
        prefs.getString('saved_device_pin') ??
        '';

    if (uid.isNotEmpty) {
      try {
        final snapshot =
            await FirebaseDatabase.instance.ref('users/$uid').get();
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
      _role = role;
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
    final errorColor = Theme.of(context).colorScheme.error;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: errorColor),
            const SizedBox(width: 8),
            const Expanded(child: Text('Удаление профиля')),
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
            ),
            const SizedBox(height: 16),
            TextField(
              controller: confirmController,
              autofocus: true,
              obscureText: hasPassword,
              decoration: InputDecoration(
                labelText: hasPassword ? 'Пароль аккаунта' : 'Введите УДАЛИТЬ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: errorColor,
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось удалить профиль: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? AppTheme.darkBackground : AppTheme.parentBackground;
    final textPrimary =
        isDark ? AppTheme.darkTextPrimary : AppTheme.parentTextPrimary;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'Профиль',
          style: TextStyle(
            color: textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: textPrimary))
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: ProfileEditorCard(
                  name: _name,
                  role: _role,
                  birthDate: _birthDate,
                  login: _login,
                  password: _password,
                  pin: _pin,
                  avatarHash: _avatarHash,
                  showPinField: true,
                  showBiometricToggle: _isBioSupported,
                  biometricValue: _isBioEnabled,
                  onBiometricChanged: (val) =>
                      setState(() => _isBioEnabled = val),
                  availableRoles: const ['Мама', 'Папа'],
                  defaultDisplayName: 'Родитель',
                  fallbackAvatarIcon: Icons.person,
                  accentColor: theme.colorScheme.primary,
                  initialBirthDate: DateTime(now.year - 30, 1, 1),
                  firstBirthDate: DateTime(1940),
                  lastBirthDate: DateTime(now.year - 14),
                  isSaving: _isSaving,
                  onNameChanged: (v) => setState(() => _name = v),
                  onRoleChanged: (v) => setState(() => _role = v),
                  onBirthDateChanged: (v) => setState(() => _birthDate = v),
                  onLoginChanged: (v) => setState(() => _login = v),
                  onPasswordChanged: (v) => setState(() => _password = v),
                  onPinChanged: (v) => setState(() => _pin = v),
                  onAvatarChanged: (v) => setState(() => _avatarHash = v),
                  onSave: _saveProfile,
                  onClose: () => Navigator.pop(context),
                  onDelete: _confirmDeleteProfileWithPassword,
                ),
              ),
            ),
    );
  }
}