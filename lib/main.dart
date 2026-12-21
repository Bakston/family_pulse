import 'dart:async';
import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_theme.dart';
import 'core/services/app_log_service.dart';
import 'core/services/chat_notification_service.dart';
import 'core/services/family_chat_service.dart';
import 'core/services/github_update_service.dart';
import 'core/services/location_service.dart';
import 'core/services/parent_security_service.dart';
import 'features/auth/initial_session_wrapper.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    ErrorWidget.builder = (FlutterErrorDetails details) {
      final theme = AppTheme.themeModeNotifier.value == ThemeMode.dark
          ? AppTheme.darkTheme
          : AppTheme.lightTheme;
      return Material(
        color: theme.scaffoldBackgroundColor,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: theme.colorScheme.error.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: theme.colorScheme.error,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ошибка отображения блока',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    details.exceptionAsString(),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    };

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      AppLogService.error('FLUTTER_UI', details.exception, details.stack);
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      AppLogService.error('DART_ASYNC', error, stack);
      return true;
    };

    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    await AppTheme.loadThemeMode();

    await Firebase.initializeApp();
    await _ensureFirebaseAuthSignedIn();
    await ChatNotificationService.handleInitialLaunchIfNeeded();

    final prefs = await SharedPreferences.getInstance();
    final userType = prefs.getString('user_type') ?? '';

    if (userType == 'child') {
      final childId = prefs.getString('saved_child_id') ?? '';
      if (childId.isNotEmpty) {
        unawaited(LocationService.startChildLocationTracking(childId: childId));
        unawaited(_bootstrapChildChatNotifications(childId));
      }
    } else if (userType == 'parent') {
      ParentSecurityService.isSessionUnlocked = false;
      final uid = prefs.getString('user_uid') ?? '';
      if (uid.isNotEmpty) {
        unawaited(_bootstrapParentChatNotifications(uid));
      }
    }

    runApp(const FamilyPulseApp());
  }, (Object error, StackTrace stack) {
    AppLogService.error('DART_ZONE', error, stack);
  });
}

Future<void> _ensureFirebaseAuthSignedIn() async {
  try {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) return;

    final credential = await auth.signInAnonymously();
    AppLogService.info(
      'AUTH_BOOT',
      'Анонимная сессия Firebase активна: ${credential.user?.uid}',
    );
  } catch (e, s) {
    AppLogService.error('AUTH_BOOT', e, s);
  }
}

Future<void> _bootstrapChildChatNotifications(String childId) async {
  try {
    final snap = await FirebaseDatabase.instance
        .ref('children/$childId/parentUid')
        .get();
    final parentUid = snap.value?.toString() ?? '';
    if (parentUid.isEmpty) return;

    final chatId = await FamilyChatService.resolveChatIdForChild(parentUid);
    if (chatId.isNotEmpty) {
      await ChatNotificationService.startListening(
        chatId: chatId,
        currentMemberId: childId,
      );
    }
  } catch (e, s) {
    AppLogService.error('BOOT_CHILD_CHAT', e, s);
  }
}

Future<void> _bootstrapParentChatNotifications(String uid) async {
  try {
    final chatId = await FamilyChatService.resolveChatIdForChild(uid);
    if (chatId.isNotEmpty) {
      await ChatNotificationService.startListening(
        chatId: chatId,
        currentMemberId: uid,
      );
    }
  } catch (e, s) {
    AppLogService.error('BOOT_PARENT_CHAT', e, s);
  }
}

class FamilyPulseApp extends StatefulWidget {
  const FamilyPulseApp({super.key});

  @override
  State<FamilyPulseApp> createState() => _FamilyPulseAppState();
}

class _FamilyPulseAppState extends State<FamilyPulseApp>
    with WidgetsBindingObserver {
  bool _wasUnlockedBeforePause = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = navigatorKey.currentContext;
      if (context != null) {
        GithubUpdateService.attachContext(context);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      if (ParentSecurityService.isSessionUnlocked) {
        _wasUnlockedBeforePause = true;
        ParentSecurityService.isSessionUnlocked = false;
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_wasUnlockedBeforePause) {
        _wasUnlockedBeforePause = false;
        navigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const InitialSessionWrapper()),
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeModeNotifier,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'FamilyPulse',
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: mode,
          home: const InitialSessionWrapper(),
        );
      },
    );
  }
}