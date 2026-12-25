import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../child/screens/child_panel_screen.dart';
import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/parent_security_service.dart';
import '../../features/widgets/soft_surface.dart';
import '../../parent/screens/parent_lock_screen.dart';
import '../../parent/screens/parent_panel_screen.dart';
import 'welcome_screen.dart';

class InitialSessionWrapper extends StatefulWidget {
  const InitialSessionWrapper({super.key});

  @override
  State<InitialSessionWrapper> createState() => _InitialSessionWrapperState();
}

class _InitialSessionWrapperState extends State<InitialSessionWrapper> {
  bool _isLoading = true;
  String? _userType;
  String? _userUid;
  String? _childId;
  String _childName = 'Ребёнок';
  bool _hasParentSecurity = false;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var userType = prefs.getString('user_type')?.trim();
      var userUid = prefs.getString('user_uid')?.trim();
      final hasPin = await ParentSecurityService.hasPin();

      // Если сессия отсутствует и нет PIN-кода — не оставляем «пустой» режим родителя.
      if (userType == 'parent' &&
          (userUid == null || userUid.isEmpty) &&
          !hasPin &&
          FirebaseAuth.instance.currentUser == null) {
        userType = null;
        userUid = null;
      }

      if ((userType == null || userType.isEmpty) &&
          userUid != null &&
          userUid.isNotEmpty) {
        userType = 'parent';
      }

      final childId =
          (prefs.getString('saved_child_id') ?? prefs.getString('child_id'))
              ?.trim();
      final childName =
          (prefs.getString('saved_child_name') ?? 'Ребёнок').trim();

      if (!mounted) return;
      setState(() {
        _userType = userType;
        _userUid = userUid;
        _childId = childId;
        _childName = childName.isEmpty ? 'Ребёнок' : childName;
        _hasParentSecurity = hasPin;
        _isLoading = false;
      });
    } catch (e, st) {
      AppLogService.error('SESSION_CHECK', 'Ошибка проверки сессии: $e', st);
      if (!mounted) return;
      setState(() {
        _userType = null;
        _userUid = null;
        _childId = null;
        _hasParentSecurity = false;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context);

    if (_isLoading) {
      return Scaffold(
        backgroundColor: soft.background,
        body: Center(
          child: SoftSurface(
            radius: 28,
            padding: const EdgeInsets.all(24),
            child: CircularProgressIndicator(color: soft.accent),
          ),
        ),
      );
    }

    final hasParentUid = _userUid != null && _userUid!.isNotEmpty;
    if (_userType == 'parent' && (hasParentUid || _hasParentSecurity)) {
      if (ParentSecurityService.isSessionUnlocked) {
        return const ParentPanelScreen();
      }
      return const ParentLockScreen(
        childDashboard: ParentPanelScreen(),
      );
    }

    if (_userType == 'child' && _childId != null && _childId!.isNotEmpty) {
      return ChildPanelScreen(childName: _childName);
    }

    return const RoleSelectionScreen();
  }
}