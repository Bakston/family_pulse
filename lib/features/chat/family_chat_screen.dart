import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

import '../../child/screens/child_tasks_screen.dart';
import '../../core/app_theme.dart';
import '../../core/services/chat_notification_service.dart';
import '../../core/services/family_chat_service.dart';
import '../../parent/screens/child_apps_screen.dart';
import '../../parent/screens/child_tasks_management_screen.dart';

class FamilyChatScreen extends StatefulWidget {
  final String chatId;
  final String currentUserId;
  final String currentUserName;
  final String currentUserRole; // 'parent' или 'child'
  final String childGender; // 'boy' или 'girl' (для палитры ребёнка)
  final List<String> allFamilyMemberIds;

  const FamilyChatScreen({
    super.key,
    required this.chatId,
    required this.currentUserId,
    required this.currentUserName,
    required this.currentUserRole,
    this.childGender = 'boy',
    required this.allFamilyMemberIds,
  });

  @override
  State<FamilyChatScreen> createState() => _FamilyChatScreenState();
}

class _FamilyChatScreenState extends State<FamilyChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;
  final Set<String> _processingActionMessageIds = {};

  @override
  void initState() {
    super.initState();
    ChatNotificationService.isChatScreenOpen = true;
    _resetUnread();
  }

  @override
  void dispose() {
    ChatNotificationService.isChatScreenOpen = false;
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _resetUnread() {
    FamilyChatService.markAsRead(
      chatId: widget.chatId,
      memberId: widget.currentUserId,
    );
  }

  String _formatMessageTime(int millis) {
    if (millis <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatDayDivider(int millis) {
    if (millis <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(msgDay).inDays;

    if (diffDays == 0) return 'Сегодня';
    if (diffDays == 1) return 'Вчера';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d.$m.${dt.year}';
  }

  Future<void> _sendMessage([String? presetText]) async {
    final text = (presetText ?? _messageController.text).trim();
    if (text.isEmpty || _isSending) return;

    if (presetText == null) {
      _messageController.clear();
    }

    setState(() => _isSending = true);
    try {
      await FamilyChatService.sendTextMessage(
        chatId: widget.chatId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderRole: widget.currentUserRole,
        text: text,
        allFamilyMemberIds: widget.allFamilyMemberIds,
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _handleAcceptTaskAction({
    required String messageId,
    required String childId,
    required String taskId,
  }) async {
    if (_processingActionMessageIds.contains(messageId)) return;
    setState(() => _processingActionMessageIds.add(messageId));

    try {
      final ok = await FamilyChatService.acceptTaskFromChat(
        chatId: widget.chatId,
        messageId: messageId,
        childId: childId,
        childName: widget.currentUserName,
        taskId: taskId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Задание принято! Оно появилось в активных заданиях.'
                : 'Это задание уже неактуально или выполнено.',
          ),
          backgroundColor: ok ? AppTheme.successColor : AppTheme.warningColor,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _processingActionMessageIds.remove(messageId));
      }
    }
  }

  Future<void> _handleSystemCardTap(Map<String, dynamic>? action) async {
    if (action == null) return;
    final kind = action['kind']?.toString() ?? '';
    final targetChildId = action['childId']?.toString() ?? '';

    if (kind == 'app_unlock_request' &&
        widget.currentUserRole == 'parent' &&
        targetChildId.isNotEmpty) {
      String childName = 'Ребёнок';
      try {
        final snap = await FirebaseDatabase.instance
            .ref('children/$targetChildId/name')
            .get();
        if (snap.exists && snap.value != null) {
          childName = snap.value.toString();
        }
      } catch (_) {}

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChildAppsScreen(
            childId: targetChildId,
            childName: childName,
            initialPackageName: action['packageName']?.toString(),
          ),
        ),
      );
      return;
    }

    if (kind == 'accept_task' || kind == 'open_tasks') {
      if (widget.currentUserRole == 'child') {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChildTasksScreen(
              childId: widget.currentUserId,
              childName: widget.currentUserName,
              gender: widget.childGender,
            ),
          ),
        );
      } else if (targetChildId.isNotEmpty) {
        String childName = 'Ребёнок';
        try {
          final snap = await FirebaseDatabase.instance
              .ref('children/$targetChildId/name')
              .get();
          if (snap.exists && snap.value != null) {
            childName = snap.value.toString();
          }
        } catch (_) {}

        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChildTasksManagementScreen(
              childId: targetChildId,
              childName: childName,
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isParent = widget.currentUserRole == 'parent';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;

    final Color backgroundColor = isParent
        ? (isDark ? AppTheme.darkBackground : AppTheme.parentBackground)
        : (isDark
            ? AppTheme.darkBackground
            : AppTheme.getPalette('child', gender: widget.childGender)
                .background);

    final Color surfaceColor =
        isDark ? AppTheme.darkSurface : AppTheme.parentSurface;
    final Color elevatedSurface =
        isDark ? AppTheme.darkSurfaceElevated : AppTheme.lightButtonFill;
    final Color borderColor =
        isDark ? AppTheme.darkButtonBorder : AppTheme.lightButtonBorder;
    final Color textPrimary =
        isDark ? AppTheme.darkTextPrimary : AppTheme.parentTextPrimary;
    final Color textSecondary =
        isDark ? AppTheme.darkTextSecondary : AppTheme.parentTextSecondary;

    const List<String> childQuickPhrases = [
      'Я в школе 📚',
      'Я уже дома 🏠',
      'Выхожу домой 🚶',
      'Перезвоните, пожалуйста 📞',
    ];

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
        title: Row(
          children: [
            Icon(Icons.forum_rounded, color: textPrimary, size: 22),
            const SizedBox(width: 10),
            Text(
              'Семейный чат',
              style: TextStyle(
                color: textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: widget.chatId.isEmpty
                  ? Center(
                      child: Text(
                        'Чат не инициализирован',
                        style: TextStyle(color: textSecondary),
                      ),
                    )
                  : StreamBuilder<DatabaseEvent>(
                      stream: FirebaseDatabase.instance
                          .ref('familyChats/${widget.chatId}/messages')
                          .orderByChild('timestamp')
                          .limitToLast(100)
                          .onValue,
                      builder: (context, snapshot) {
                        _resetUnread();

                        final List messages = [];
                        if (snapshot.hasData &&
                            snapshot.data!.snapshot.value != null) {
                          final rawMap = Map<dynamic, dynamic>.from(
                            snapshot.data!.snapshot.value as Map,
                          );
                          rawMap.forEach((key, val) {
                            if (val is Map) {
                              messages.add({
                                'id': key.toString(),
                                'type': val['type']?.toString() ?? 'text',
                                'senderId': val['senderId']?.toString() ?? '',
                                'senderName':
                                    val['senderName']?.toString() ?? 'Участник',
                                'senderRole':
                                    val['senderRole']?.toString() ?? 'parent',
                                'text': val['text']?.toString() ?? '',
                                'timestamp': int.tryParse(
                                      val['timestamp']?.toString() ?? '0',
                                    ) ??
                                    0,
                                'action': val['action'] is Map
                                    ? Map<String, dynamic>.from(
                                        val['action'] as Map,
                                      )
                                    : null,
                              });
                            }
                          });
                          messages.sort(
                            (a, b) => (a['timestamp'] as int)
                                .compareTo(b['timestamp'] as int),
                          );
                        }

                        if (messages.isEmpty) {
                          return Center(
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 32,
                              ),
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: borderColor),
                              ),
                              child: Text(
                                'Здесь будут отображаться сообщения вашей семьи и важные события (задания, геозоны, цели).\n\nНапишите первое сообщение!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.4,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                          );
                        }

                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (_scrollController.hasClients) {
                            _scrollController.jumpTo(
                              _scrollController.position.maxScrollExtent,
                            );
                          }
                        });

                        return ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(
                            14,
                            8,
                            14,
                            12,
                          ),
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            final msg = messages[index];
                            final int ts = msg['timestamp'] as int;
                            final String dayLabel = _formatDayDivider(ts);
                            final String? prevDayLabel = index > 0
                                ? _formatDayDivider(
                                    messages[index - 1]['timestamp'] as int,
                                  )
                                : null;
                            final bool showDateHeader = dayLabel.isNotEmpty &&
                                dayLabel != prevDayLabel;

                            final bool isSystem = msg['type'] == 'system';
                            final bool isMine =
                                msg['senderId'] == widget.currentUserId;

                            return Column(
                              children: [
                                if (showDateHeader)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: elevatedSurface,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Text(
                                        dayLabel,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: textSecondary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (isSystem)
                                  _buildSystemEventBubble(
                                    messageId: msg['id'] as String,
                                    text: msg['text'] as String,
                                    timeStr: _formatMessageTime(ts),
                                    action:
                                        msg['action'] as Map<String, dynamic>?,
                                    isParent: isParent,
                                    isDark: isDark,
                                    colorScheme: colorScheme,
                                    borderColor: borderColor,
                                  )
                                else
                                  _buildMessageBubble(
                                    senderName: msg['senderName'] as String,
                                    text: msg['text'] as String,
                                    timeStr: _formatMessageTime(ts),
                                    isMine: isMine,
                                    isDark: isDark,
                                    colorScheme: colorScheme,
                                    surfaceColor: surfaceColor,
                                    borderColor: borderColor,
                                    textPrimary: textPrimary,
                                    textSecondary: textSecondary,
                                  ),
                              ],
                            );
                          },
                        );
                      },
                    ),
            ),
            if (!isParent)
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: childQuickPhrases.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final phrase = childQuickPhrases[idx];
                    return ActionChip(
                      backgroundColor: surfaceColor,
                      side: BorderSide(color: borderColor),
                      label: Text(
                        phrase,
                        style: TextStyle(
                          fontSize: 12,
                          color: textPrimary,
                        ),
                      ),
                      onPressed: () => _sendMessage(phrase),
                    );
                  },
                ),
              ),
            Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 15,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Написать в семейный чат...',
                        hintStyle: TextStyle(color: textSecondary),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: _isSending ? null : () => _sendMessage(),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colorScheme.primary,
                      ),
                      child: Icon(
                        Icons.send_rounded,
                        size: 20,
                        color: colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSystemEventBubble({
    required String messageId,
    required String text,
    required String timeStr,
    required Map<String, dynamic>? action,
    required bool isParent,
    required bool isDark,
    required ColorScheme colorScheme,
    required Color borderColor,
  }) {
    final String kind = action?['kind']?.toString() ?? '';
    final String targetChildId = action?['childId']?.toString() ?? '';
    final String taskId = action?['taskId']?.toString() ?? '';
    final bool isCompleted = action?['isCompleted'] == true;
    final String buttonLabel =
        action?['buttonLabel']?.toString() ?? 'Принять задание';

    final bool canChildAcceptTask = !isParent &&
        kind == 'accept_task' &&
        targetChildId == widget.currentUserId &&
        taskId.isNotEmpty;

    final bool canParentOpenAppAccess = isParent &&
        kind == 'app_unlock_request' &&
        targetChildId.isNotEmpty;

    final bool hasInlineButton = canChildAcceptTask || canParentOpenAppAccess;
    final bool isClickable = action != null && kind.isNotEmpty;
    final bool isProcessing = _processingActionMessageIds.contains(messageId);

    final Color systemBg = isDark
        ? AppTheme.darkSurfaceElevated
        : colorScheme.primary.withValues(alpha: 0.08);
    final Color systemFg =
        isDark ? AppTheme.darkTextPrimary : colorScheme.primary;
    final Color systemMuted =
        isDark ? AppTheme.darkTextSecondary : colorScheme.onSurfaceVariant;

    return GestureDetector(
      onTap: isClickable ? () => _handleSystemCardTap(action) : null,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: systemBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: systemFg,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: systemFg,
                    ),
                  ),
                ),
                if (timeStr.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    timeStr,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: systemMuted,
                    ),
                  ),
                ],
                if (isClickable && !hasInlineButton) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: systemFg,
                  ),
                ],
              ],
            ),
            if (canChildAcceptTask) ...[
              const SizedBox(height: 8),
              if (isCompleted)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.successColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: const Text(
                    '✓ Принято в работу',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.successColor,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 34,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    onPressed: isProcessing
                        ? null
                        : () => _handleAcceptTaskAction(
                              messageId: messageId,
                              childId: targetChildId,
                              taskId: taskId,
                            ),
                    icon: isProcessing
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.onPrimary,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline, size: 16),
                    label: Text(
                      buttonLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
            if (canParentOpenAppAccess) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 34,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: () => _handleSystemCardTap(action),
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: Text(
                    action?['buttonLabel']?.toString() ?? 'Настройки доступа',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble({
    required String senderName,
    required String text,
    required String timeStr,
    required bool isMine,
    required bool isDark,
    required ColorScheme colorScheme,
    required Color surfaceColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final Color bubbleColor = isMine ? colorScheme.primary : surfaceColor;
    final Color textColor = isMine ? colorScheme.onPrimary : textPrimary;
    final Color nameColor = colorScheme.primary;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.76,
        ),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMine ? 18 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 18),
          ),
          border: isMine ? null : Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isMine) ...[
              Text(
                senderName,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: nameColor,
                ),
              ),
              const SizedBox(height: 2),
            ],
            Text(
              text,
              style: TextStyle(
                fontSize: 14.5,
                color: textColor,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              timeStr,
              style: TextStyle(
                fontSize: 10.5,
                color: isMine
                    ? colorScheme.onPrimary.withValues(alpha: 0.75)
                    : textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}