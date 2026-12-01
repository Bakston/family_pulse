import 'package:material_ui/material_ui.dart';

class FamilyChatCard extends StatelessWidget {
  final int unreadCount;
  final String lastMessage;
  final String lastSenderName;
  final VoidCallback onOpenChat;

  const FamilyChatCard({
    super.key,
    required this.unreadCount,
    required this.lastMessage,
    required this.lastSenderName,
    required this.onOpenChat,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasUnread = unreadCount > 0;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onOpenChat,
      child: Card(
        elevation: 5,
        color: Colors.white.withValues(alpha: 0.92),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: hasUnread
              ? BorderSide(color: Colors.blue.shade400, width: 1.5)
              : BorderSide.none,
        ),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: hasUnread
                          ? Colors.blue.shade50
                          : Colors.grey.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.forum_rounded,
                      size: 26,
                      color: hasUnread ? Colors.blue.shade700 : Colors.blueGrey,
                    ),
                  ),
                  if (hasUnread)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Семейный чат',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hasUnread
                          ? (unreadCount == 1
                              ? 'Новое уведомление'
                              : 'Новые уведомления ($unreadCount)')
                          : 'Уведомлений нет',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            hasUnread ? FontWeight.w700 : FontWeight.w500,
                        color: hasUnread
                            ? Colors.blue.shade700
                            : Colors.black54,
                      ),
                    ),
                    if (lastMessage.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        lastSenderName.isNotEmpty
                            ? '$lastSenderName: $lastMessage'
                            : lastMessage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.black45,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      hasUnread ? Colors.blue.shade700 : Colors.blueGrey.shade50,
                  foregroundColor:
                      hasUnread ? Colors.white : Colors.blueGrey.shade800,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: onOpenChat,
                child: const Text(
                  'Перейти',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}