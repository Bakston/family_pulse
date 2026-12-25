import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/services/app_log_service.dart';
import '../../core/services/family_chat_service.dart';
import '../widgets/soft_action_button.dart';
import '../widgets/soft_surface.dart';

class FamilyChatScreen extends StatefulWidget {
  final String chatId;
  final String currentUserId;
  final String currentUserName;
  final String currentUserRole; // 'parent' | 'child'
  final String currentUserGender; // 'boy' | 'girl'
  final List<String> allFamilyMemberIds;
  final Map<String, String> memberAvatars;

  const FamilyChatScreen({
    super.key,
    required this.chatId,
    required this.currentUserId,
    required this.currentUserName,
    this.currentUserRole = 'parent',
    this.currentUserGender = 'boy',
    this.allFamilyMemberIds = const [],
    this.memberAvatars = const {},
  });

  @override
  State<FamilyChatScreen> createState() => _FamilyChatScreenState();
}

class _FamilyChatScreenState extends State<FamilyChatScreen> {
  static const List<String> _monthsGenitiveRu = [
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isSending = false;
  int _lastMessageCount = 0;

  DatabaseReference get _messagesRef =>
      FirebaseDatabase.instance.ref('familyChats/${widget.chatId}/messages');

  @override
  void initState() {
    super.initState();
    unawaited(_markChatAsRead());
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _markChatAsRead() async {
    if (widget.chatId.isEmpty || widget.currentUserId.isEmpty) return;
    try {
      await FamilyChatService.markAsRead(
        chatId: widget.chatId,
        memberId: widget.currentUserId,
      );
    } catch (e, st) {
      AppLogService.error('FAMILY_CHAT_READ', '$e', st);
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending || widget.chatId.isEmpty) return;

    setState(() => _isSending = true);
    _messageController.clear();

    try {
      await FamilyChatService.sendTextMessage(
        chatId: widget.chatId,
        senderId: widget.currentUserId,
        senderName: widget.currentUserName,
        senderRole: widget.currentUserRole,
        text: text,
        allFamilyMemberIds: widget.allFamilyMemberIds,
      );

      _scrollToBottom(animated: true);
    } catch (e, st) {
      AppLogService.error('FAMILY_CHAT_SEND', '$e', st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось отправить сообщение')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _scrollToBottom({bool animated = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (animated) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    });
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDateDivider(int timestampMs) {
    if (timestampMs <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));

    if (_isSameDay(dt, now)) return 'Сегодня';
    if (_isSameDay(dt, yesterday)) return 'Вчера';

    final month = _monthsGenitiveRu[(dt.month - 1).clamp(0, 11)];
    if (dt.year == now.year) {
      return '${dt.day} $month';
    }
    return '${dt.day} $month ${dt.year}';
  }

  String _formatTime(int timestampMs) {
    if (timestampMs <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(
      context,
      role: widget.currentUserRole,
      gender: widget.currentUserGender,
    );

    final memberCount = widget.allFamilyMemberIds
        .where((id) => id.trim().isNotEmpty)
        .toSet()
        .length;

    return Scaffold(
      backgroundColor: soft.background,
      appBar: AppBar(
        backgroundColor: soft.background,
        elevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            SoftAvatarRing(
              size: 38,
              online: true,
              role: widget.currentUserRole,
              gender: widget.currentUserGender,
              child: Icon(
                Icons.groups_rounded,
                size: 20,
                color: soft.accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Семейный чат',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: soft.textPrimary,
                    ),
                  ),
                  Text(
                    memberCount > 0
                        ? 'Общая группа • $memberCount уч.'
                        : 'Общая группа семьи',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: soft.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<DatabaseEvent>(
                stream: _messagesRef
                    .orderByChild('timestamp')
                    .limitToLast(100)
                    .onValue,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: SoftSurface(
                          child: Text(
                            'Ошибка загрузки чата: ${snapshot.error}',
                            style: const TextStyle(color: AppTheme.errorColor),
                          ),
                        ),
                      ),
                    );
                  }

                  final raw = snapshot.data?.snapshot.value;
                  final List<_ChatMessage> messages = [];

                  if (raw is Map) {
                    raw.forEach((key, value) {
                      if (value is! Map) return;
                      final map = Map<dynamic, dynamic>.from(value);
                      final actionMap = map['action'] is Map
                          ? Map<String, dynamic>.from(map['action'] as Map)
                          : null;
                      messages.add(
                        _ChatMessage(
                          id: key.toString(),
                          type: map['type']?.toString() ?? 'text',
                          senderId: map['senderId']?.toString() ?? '',
                          senderName:
                              map['senderName']?.toString() ?? 'Участник',
                          senderRole: map['senderRole']?.toString() ?? 'parent',
                          text: map['text']?.toString() ?? '',
                          timestamp: int.tryParse(
                                map['timestamp']?.toString() ?? '0',
                              ) ??
                              0,
                          action: actionMap,
                        ),
                      );
                    });
                    messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
                  }

                  if (messages.length != _lastMessageCount) {
                    _lastMessageCount = messages.length;
                    _scrollToBottom(animated: messages.length > 1);
                    unawaited(_markChatAsRead());
                  }

                  if (messages.isEmpty) {
                    return Center(
                      child: SoftInsetBox(
                        margin: const EdgeInsets.symmetric(horizontal: 28),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        child: Text(
                          'Сообщений пока нет. Напишите первым в общий чат семьи.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: soft.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      final isSystem =
                          msg.type == 'system' || msg.senderRole == 'system';
                      final isMe =
                          !isSystem && msg.senderId == widget.currentUserId;

                      final prev = index > 0 ? messages[index - 1] : null;
                      final prevDt = prev != null && prev.timestamp > 0
                          ? DateTime.fromMillisecondsSinceEpoch(prev.timestamp)
                          : null;
                      final currDt = msg.timestamp > 0
                          ? DateTime.fromMillisecondsSinceEpoch(msg.timestamp)
                          : null;

                      final showDateDivider = currDt != null &&
                          (prevDt == null || !_isSameDay(prevDt, currDt));

                      final showHeader = showDateDivider ||
                          prev == null ||
                          prev.senderId != msg.senderId ||
                          (prev.type == 'system') != isSystem ||
                          (msg.timestamp - prev.timestamp).abs() > 5 * 60 * 1000;

                      final next = index + 1 < messages.length
                          ? messages[index + 1]
                          : null;
                      final nextDt = next != null && next.timestamp > 0
                          ? DateTime.fromMillisecondsSinceEpoch(next.timestamp)
                          : null;
                      final nextSameDay = currDt != null &&
                          nextDt != null &&
                          _isSameDay(currDt, nextDt);

                      final showAvatar = !isMe &&
                          (next == null ||
                              !nextSameDay ||
                              next.senderId != msg.senderId ||
                              (next.type == 'system') != isSystem ||
                              (next.timestamp - msg.timestamp).abs() >
                                  5 * 60 * 1000);

                      final avatarAssetOrBase64 =
                          widget.memberAvatars[msg.senderId] ?? '';

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showDateDivider)
                            _DateDividerChip(
                              label: _formatDateDivider(msg.timestamp),
                              role: widget.currentUserRole,
                              gender: widget.currentUserGender,
                            ),
                          _MessageBubble(
                            message: msg,
                            isMe: isMe,
                            isSystem: isSystem,
                            showHeader: showHeader,
                            showAvatar: showAvatar,
                            avatarSource: avatarAssetOrBase64,
                            timeLabel: _formatTime(msg.timestamp),
                            role: widget.currentUserRole,
                            gender: widget.currentUserGender,
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            _ChatComposer(
              controller: _messageController,
              isSending: _isSending,
              role: widget.currentUserRole,
              gender: widget.currentUserGender,
              onSend: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatMessage {
  final String id;
  final String type;
  final String senderId;
  final String senderName;
  final String senderRole;
  final String text;
  final int timestamp;
  final Map<String, dynamic>? action;

  const _ChatMessage({
    required this.id,
    required this.type,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.text,
    required this.timestamp,
    this.action,
  });
}

class _DateDividerChip extends StatelessWidget {
  final String label;
  final String role;
  final String gender;

  const _DateDividerChip({
    required this.label,
    required this.role,
    required this.gender,
  });

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox.shrink();
    final soft = AppTheme.softOf(context, role: role, gender: gender);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: soft.panelSurface
                .withValues(alpha: soft.isDark ? 0.85 : 0.92),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: soft.border.withValues(alpha: 0.7)),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: soft.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final _ChatMessage message;
  final bool isMe;
  final bool isSystem;
  final bool showHeader;
  final bool showAvatar;
  final String avatarSource;
  final String timeLabel;
  final String role;
  final String gender;

  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.isSystem,
    required this.showHeader,
    required this.showAvatar,
    required this.avatarSource,
    required this.timeLabel,
    required this.role,
    required this.gender,
  });

  IconData _resolveSystemSourceIcon() {
    final lower = message.text.toLowerCase();
    final kind = message.action?['kind']?.toString().toLowerCase() ?? '';
    if (lower.contains('геозон') ||
        lower.contains('gps') ||
        lower.contains('покинул') ||
        lower.contains('вошёл')) {
      return Icons.location_on_rounded;
    }
    if (kind.contains('task') || lower.contains('задан')) {
      return Icons.assignment_turned_in_rounded;
    }
    if (lower.contains('батаре') || lower.contains('заряд')) {
      return Icons.battery_alert_rounded;
    }
    return Icons.notifications_active_rounded;
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts[1].characters.first)
        .toUpperCase();
  }

  Widget _buildAvatar(SoftThemeExtension soft) {
    const double size = 32;
    if (isSystem) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppTheme.warningColor
              .withValues(alpha: soft.isDark ? 0.24 : 0.16),
          shape: BoxShape.circle,
          border: Border.all(
            color: AppTheme.warningColor.withValues(alpha: 0.55),
          ),
        ),
        child: Icon(
          _resolveSystemSourceIcon(),
          size: 17,
          color: AppTheme.warningColor,
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: soft.panelSurface,
        shape: BoxShape.circle,
        border: Border.all(color: soft.border),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials(message.senderName),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: soft.textPrimary.withValues(alpha: 0.85),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);
    const double avatarSlotWidth = 38;

    return Padding(
      padding: EdgeInsets.only(top: showHeader ? 10 : 3, bottom: 2),
      child: Column(
        crossAxisAlignment:
            isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (showHeader)
            Padding(
              padding: EdgeInsets.only(
                left: isMe ? 6 : avatarSlotWidth + 6,
                right: 6,
                bottom: 3,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isMe) ...[
                    Text(
                      isSystem ? 'Система' : message.senderName,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isSystem
                            ? AppTheme.warningColor
                            : soft.textPrimary.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (timeLabel.isNotEmpty)
                    Text(
                      timeLabel,
                      style: TextStyle(
                        fontSize: 11,
                        color: soft.textSecondary,
                      ),
                    ),
                  if (isMe) ...[
                    const SizedBox(width: 6),
                    Text(
                      'Вы',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: soft.accent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          Row(
            mainAxisAlignment:
                isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMe)
                SizedBox(
                  width: avatarSlotWidth,
                  child: showAvatar
                      ? Align(
                          alignment: Alignment.bottomLeft,
                          child: _buildAvatar(soft),
                        )
                      : null,
                ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.75,
                ),
                child: isMe
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: soft.outsetShadows(
                            blur: 14,
                            offset: 5,
                            strength: 1.0,
                          ),
                        ),
                        child: SoftSurface(
                          activeAccent: true,
                          role: role,
                          gender: gender,
                          shadowStrength: 1.0,
                          radius: 18,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Text(
                            message.text,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.32,
                              fontWeight: FontWeight.w500,
                              color: soft.onAccent,
                            ),
                          ),
                        ),
                      )
                    : isSystem
                        ? SoftSurface(
                            role: role,
                            gender: gender,
                            radius: 18,
                            shadowStrength: 0.65,
                            borderColor: AppTheme.warningColor.withValues(
                              alpha: 0.65,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Text(
                              message.text,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.32,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.warningColor,
                              ),
                            ),
                          )
                        : SoftSurface(
                            role: role,
                            gender: gender,
                            radius: 18,
                            shadowStrength: 0.75,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Text(
                              message.text,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.32,
                                fontWeight: FontWeight.w400,
                                color: soft.textPrimary,
                              ),
                            ),
                          ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChatComposer extends StatelessWidget {
  final TextEditingController controller;
  final bool isSending;
  final String role;
  final String gender;
  final VoidCallback onSend;

  const _ChatComposer({
    required this.controller,
    required this.isSending,
    required this.role,
    required this.gender,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final soft = AppTheme.softOf(context, role: role, gender: gender);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: SoftInsetBox(
              radius: 22,
              role: role,
              gender: gender,
              showInsetShadow: false,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                style: TextStyle(
                  fontSize: 14,
                  color: soft.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Сообщение в чат семьи...',
                  hintStyle: TextStyle(
                    fontSize: 13.5,
                    color: soft.textSecondary,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SoftActionButton(
            variant: SoftActionButtonVariant.primary,
            radius: 999,
            fullWidth: false,
            role: role,
            gender: gender,
            padding: const EdgeInsets.all(12),
            onPressed: isSending ? null : onSend,
            child: isSending
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: soft.onAccent,
                    ),
                  )
                : const Icon(Icons.send_rounded, size: 19),
          ),
        ],
      ),
    );
  }
}