import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../child/screens/child_join_screen.dart';
import '../../core/app_theme.dart';
import '../../core/services/parent_security_service.dart';
import '../../features/widgets/family_calendar_widget.dart';
import '../../features/widgets/soft_surface.dart';
import '../../parent/screens/parent_panel_screen.dart';

void _hideAndroidNavigationBar() {
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
}

/// Обёртка с фоном текущей темы для стартовых экранов (без картинок).
class AppBackgroundWrapper extends StatelessWidget {
  final Widget child;
  final PreferredSizeWidget? appBar;

  const AppBackgroundWrapper({super.key, required this.child, this.appBar});

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return Scaffold(
      backgroundColor: soft.background,
      appBar: appBar,
      body: SafeArea(child: child),
    );
  }
}

/// Экран выбора режима: «РЕБЁНОК» и «РОДИТЕЛЬ».
class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hideAndroidNavigationBar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _hideAndroidNavigationBar();
    }
  }

  Widget _buildRoleButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final soft = AppTheme.softOf(context);

    return SizedBox(
      width: 256,
      child: SoftSurface(
        radius: 999,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 26, color: soft.accent),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: soft.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppBackgroundWrapper(
      child: SizedBox.expand(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 100),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildRoleButton(
                context,
                icon: Icons.child_care_rounded,
                label: 'РЕБЁНОК',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ChildJoinScreen(),
                    ),
                  );
                },
              ),
              _buildRoleButton(
                context,
                icon: Icons.admin_panel_settings_rounded,
                label: 'РОДИТЕЛЬ',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ParentRegistrationScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Экран авторизации по логину и паролю.
class PasswordLoginScreen extends StatefulWidget {
  const PasswordLoginScreen({super.key});

  @override
  State<PasswordLoginScreen> createState() => _PasswordLoginScreenState();
}

class _PasswordLoginScreenState extends State<PasswordLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _loginController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _hideAndroidNavigationBar();
  }

  @override
  void dispose() {
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loginWithCredentials() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final enteredLogin = _loginController.text.trim();
      final enteredPassword = _passwordController.text.trim();

      final snapshot = await FirebaseDatabase.instance.ref('users').get();
      if (!snapshot.exists || snapshot.value == null) {
        throw Exception('Пользователи не найдены');
      }

      final usersMap = Map<dynamic, dynamic>.from(snapshot.value as Map);
      String? foundUid;
      Map<dynamic, dynamic>? foundUserData;

      usersMap.forEach((key, value) {
        if (value is! Map) return;
        final userData = Map<dynamic, dynamic>.from(value);
        if (userData['login']?.toString() == enteredLogin &&
            userData['password']?.toString() == enteredPassword) {
          foundUid = key.toString();
          foundUserData = userData;
        }
      });

      if (foundUid == null || foundUserData == null) {
        throw Exception('Неверный логин или пароль');
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_type', 'parent');
      await prefs.setString('user_uid', foundUid!);
      await prefs.setString('saved_device_uid', foundUid!);
      await prefs.setString(
        'user_name',
        foundUserData!['name']?.toString() ?? 'Родитель',
      );
      await prefs.setString(
        'user_role',
        foundUserData!['familyRole']?.toString() ?? 'Родитель',
      );
      await prefs.setString(
        'user_birth_date',
        foundUserData!['birthDate']?.toString() ?? '',
      );
      await prefs.setString(
        'user_avatar_hash',
        foundUserData!['avatarHash']?.toString() ?? '',
      );
      await prefs.setBool('parent_profile_ready_$foundUid', true);

      final userPin = foundUserData!['pin']?.toString().trim() ?? '';
      if (userPin.length == 4) {
        await ParentSecurityService.savePin(userPin);
      } else {
        ParentSecurityService.isSessionUnlocked = true;
      }

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const ParentPanelScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  InputDecoration _fieldDecoration(
    SoftThemeExtension soft, {
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: soft.textSecondary),
      prefixIcon: Icon(icon, color: soft.accent),
      filled: true,
      fillColor: soft.surface.withValues(alpha: 0.65),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide(color: soft.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide(color: soft.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: AppTheme.errorColor),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: AppTheme.errorColor, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return AppBackgroundWrapper(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: soft.textPrimary),
        title: Text(
          'Авторизация',
          style: TextStyle(
            color: soft.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: SoftSurface(
            radius: 30,
            padding: const EdgeInsets.all(22),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Вход в аккаунт',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: soft.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _loginController,
                    style: TextStyle(color: soft.textPrimary),
                    decoration: _fieldDecoration(
                      soft,
                      label: 'Логин',
                      icon: Icons.person_rounded,
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Введите логин' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    style: TextStyle(color: soft.textPrimary),
                    decoration: _fieldDecoration(
                      soft,
                      label: 'Пароль',
                      icon: Icons.lock_rounded,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Введите пароль'
                        : null,
                  ),
                  const SizedBox(height: 28),
                  SoftButton(
                    onPressed: _isLoading ? null : _loginWithCredentials,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: _isLoading
                        ? SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: soft.accent,
                            ),
                          )
                        : Text(
                            'ВОЙТИ',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: soft.accent,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Анкета Родителя: СОЗДАТЬ, У МЕНЯ ЕСТЬ ПРОФИЛЬ, ОТМЕНА.
class ParentRegistrationScreen extends StatefulWidget {
  const ParentRegistrationScreen({super.key});

  @override
  State<ParentRegistrationScreen> createState() =>
      _ParentRegistrationScreenState();
}

class _ParentRegistrationScreenState extends State<ParentRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  String _selectedRole = 'Папа';
  DateTime? _selectedBirthDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _hideAndroidNavigationBar();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await FamilyCalendarWidget.showPickerDialog(
      context: context,
      initialDate: _selectedBirthDate ?? DateTime(now.year - 30, 1, 1),
      firstDate: DateTime(1940),
      lastDate: DateTime(now.year - 14),
      title: 'Дата рождения',
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedBirthDate = picked;
      });
    }
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day.$month.${date.year}';
  }

  Future<void> _createParentProfile() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedBirthDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Пожалуйста, укажите дату рождения')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final newRef = FirebaseDatabase.instance.ref('users').push();
      final String generatedUid =
          newRef.key ?? 'parent_${DateTime.now().millisecondsSinceEpoch}';

      final String name = _nameController.text.trim();
      final String birthDateStr = _formatDate(_selectedBirthDate!);

      await newRef.set({
        'uid': generatedUid,
        'name': name,
        'familyRole': _selectedRole,
        'birthDate': birthDateStr,
        'createdAt': ServerValue.timestamp,
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_type', 'parent');
      await prefs.setString('user_uid', generatedUid);
      await prefs.setString('saved_device_uid', generatedUid);
      await prefs.setString('user_name', name);
      await prefs.setString('user_role', _selectedRole);
      await prefs.setString('user_birth_date', birthDateStr);
      await prefs.setBool('parent_profile_ready_$generatedUid', true);
      ParentSecurityService.isSessionUnlocked = true;

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const ParentPanelScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка создания профиля: $e')),
      );
    }
  }

  InputDecoration _fieldDecoration(
    SoftThemeExtension soft, {
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: soft.textSecondary),
      prefixIcon: Icon(icon, color: soft.accent),
      filled: true,
      fillColor: soft.surface.withValues(alpha: 0.65),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide(color: soft.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide(color: soft.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: AppTheme.errorColor),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: AppTheme.errorColor, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    return AppBackgroundWrapper(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: soft.textPrimary),
        title: Text(
          'Анкета родителя',
          style: TextStyle(
            color: soft.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: SoftSurface(
            radius: 30,
            padding: const EdgeInsets.all(22),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Создание профиля',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: soft.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _nameController,
                    style: TextStyle(color: soft.textPrimary),
                    decoration: _fieldDecoration(
                      soft,
                      label: 'Ваше имя',
                      icon: Icons.person_rounded,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Введите имя';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedRole,
                    dropdownColor: soft.surface,
                    style: TextStyle(color: soft.textPrimary),
                    decoration: _fieldDecoration(
                      soft,
                      label: 'Роль в семье',
                      icon: Icons.supervisor_account_rounded,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Мама', child: Text('Мама')),
                      DropdownMenuItem(value: 'Папа', child: Text('Папа')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedRole = value);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _pickBirthDate,
                    borderRadius: BorderRadius.circular(24),
                    child: InputDecorator(
                      decoration: _fieldDecoration(
                        soft,
                        label: 'Дата рождения',
                        icon: Icons.cake_rounded,
                      ),
                      child: Text(
                        _selectedBirthDate == null
                            ? 'Календарь'
                            : _formatDate(_selectedBirthDate!),
                        style: TextStyle(
                          fontSize: 16,
                          color: _selectedBirthDate == null
                              ? soft.textSecondary
                              : soft.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SoftButton(
                    onPressed: _isSaving ? null : _createParentProfile,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    child: _isSaving
                        ? SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: soft.accent,
                            ),
                          )
                        : Text(
                            'СОЗДАТЬ',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: soft.accent,
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  SoftInsetBox(
                    radius: 999,
                    showInsetShadow: false,
                    padding: EdgeInsets.zero,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: _isSaving
                          ? null
                          : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const PasswordLoginScreen(),
                                ),
                              );
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.login_rounded,
                                size: 20, color: soft.textPrimary),
                            const SizedBox(width: 8),
                            Text(
                              'У МЕНЯ ЕСТЬ ПРОФИЛЬ',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: soft.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    child: Text(
                      'ОТМЕНА',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: soft.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}