import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/github_update_service.dart';
import 'folder_card_shell.dart';
import 'user_avatar_widget.dart';

class FamilyMemberInfo {
  final String name;
  final String role;
  final String birthDate;
  final String avatarHash;
  final bool isMe;
  final bool isOnline;

  const FamilyMemberInfo({
    required this.name,
    required this.role,
    required this.birthDate,
    required this.avatarHash,
    required this.isMe,
    required this.isOnline,
  });
}

class FamilyMembersCard extends StatelessWidget {
  final String currentUid;
  final String myName;
  final String myRole;
  final String myBirthDate;
  final String myAvatarHash;
  final String? linkedParentUid;
  final bool hasSecondParent;
  final List<MapEntry<String, Map<dynamic, dynamic>>> familyChildren;
  final bool Function(Map<dynamic, dynamic> userData) isParentOnline;
  final bool Function(Map<dynamic, dynamic> childData) isChildOnline;
  final VoidCallback onOpenMyProfile;
  final void Function(FamilyMemberInfo info) onMemberTap;
  final void Function(String childId, String childName) onLinkedChildTap;
  final void Function(String childId, String childName) onUnlinkedChildTap;
  final VoidCallback onAddChildTap;
  final VoidCallback onAddSecondParentTap;
  final bool initiallyExpanded;
  final bool initiallyLocked;
  final ValueChanged<bool>? onLockChanged;
  final GlobalKey<FolderCardShellState>? shellKey;

  const FamilyMembersCard({
    super.key,
    required this.currentUid,
    required this.myName,
    required this.myRole,
    required this.myBirthDate,
    required this.myAvatarHash,
    required this.linkedParentUid,
    required this.hasSecondParent,
    required this.familyChildren,
    required this.isParentOnline,
    required this.isChildOnline,
    required this.onOpenMyProfile,
    required this.onMemberTap,
    required this.onLinkedChildTap,
    required this.onUnlinkedChildTap,
    required this.onAddChildTap,
    required this.onAddSecondParentTap,
    this.initiallyExpanded = false,
    this.initiallyLocked = false,
    this.onLockChanged,
    this.shellKey,
  });

  static const Color _textPrimary = Color(0xFF1F2937);
  static const Color _textSecondary = Color(0xFF64748B);

  Widget _buildHeader() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Text(
        'Моя семья',
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: _textPrimary,
        ),
      ),
    );
  }

  Widget _buildBody() {
    final birthText = myBirthDate.isNotEmpty
        ? 'Дата рождения: $myBirthDate'
        : 'Дата рождения не указана';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: currentUid.isEmpty
          ? const SizedBox(
              height: 54,
              child: Center(child: CircularProgressIndicator()),
            )
          : Row(
              children: [
                Tooltip(
                  message: 'Редактировать профиль',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onOpenMyProfile,
                    child: UserAvatarWidget(
                      avatarBase64: myAvatarHash,
                      radius: 25,
                      fallbackIcon: Icons.person,
                      fallbackBackgroundColor: Colors.blue.shade50,
                      fallbackIconColor: Colors.blue,
                      borderWidth: 2.5,
                      borderColor: Colors.green,
                      showShadow: false,
                      updateNotifier: GithubUpdateService.activityNotifier,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$myRole $myName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        birthText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildAddMemberActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            backgroundColor: Colors.blue.shade700,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.child_care, size: 20),
          label: const Text(
            'ДОБАВИТЬ РЕБЁНКА',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          onPressed: onAddChildTap,
        ),
        if (!hasSecondParent) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              foregroundColor: Colors.blue.shade800,
              side: BorderSide(
                color: Colors.blue.shade200,
                width: 1.4,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.person_add, size: 20),
            label: const Text(
              'ВТОРОЙ РОДИТЕЛЬ',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            onPressed: onAddSecondParentTap,
          ),
        ],
      ],
    );
  }

  Widget _buildNav() {
    final cleanPartnerUid = linkedParentUid?.trim() ?? '';
    final hasPartner = hasSecondParent && cleanPartnerUid.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!hasPartner && familyChildren.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'Пока нет других членов семьи',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _textSecondary),
            ),
          ),
        if (hasPartner)
          StreamBuilder<DatabaseEvent>(
            stream: FirebaseDatabase.instance
                .ref('users/$cleanPartnerUid')
                .onValue,
            builder: (context, partnerSnapshot) {
              if (partnerSnapshot.hasError) {
                return const ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(
                    Icons.error_outline,
                    color: Colors.redAccent,
                  ),
                  title: Text('Нет доступа к профилю второго родителя'),
                );
              }

              final rawValue = partnerSnapshot.data?.snapshot.value;
              if (rawValue is! Map) {
                return const ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(
                    Icons.person_outline,
                    color: Colors.grey,
                  ),
                  title: Text('Загрузка второго члена семьи...'),
                );
              }

              final partnerData = Map<dynamic, dynamic>.from(rawValue);
              final partnerName = partnerData['name']?.toString() ?? 'Родитель';
              final partnerRole =
                  partnerData['familyRole']?.toString() ?? 'Родитель';
              final partnerBirth = partnerData['birthDate']?.toString() ?? '';
              final partnerAvatar = partnerData['avatarHash']?.toString() ?? '';
              final bool isPartnerOnline = isParentOnline(partnerData);

              return ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: UserAvatarWidget(
                  avatarBase64: partnerAvatar,
                  radius: 19,
                  fallbackIcon: Icons.person,
                  fallbackBackgroundColor: Colors.green.shade50,
                  fallbackIconColor: Colors.green,
                  borderWidth: 2.5,
                  borderColor: isPartnerOnline ? Colors.green : Colors.redAccent,
                  showShadow: false,
                ),
                title: Text(
                  '$partnerRole $partnerName',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
                subtitle: Text(
                  partnerBirth.isNotEmpty
                      ? 'Дата рождения: $partnerBirth'
                      : 'Дата рождения не указана',
                  style: const TextStyle(fontSize: 12, color: _textSecondary),
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: Colors.grey,
                ),
                onTap: () => onMemberTap(
                  FamilyMemberInfo(
                    name: partnerName,
                    role: partnerRole,
                    birthDate: partnerBirth,
                    avatarHash: partnerAvatar,
                    isMe: false,
                    isOnline: isPartnerOnline,
                  ),
                ),
              );
            },
          ),
        ...familyChildren.map((entry) {
          final childId = entry.key;
          final childData = entry.value;
          final childName = childData['name']?.toString() ?? 'Ребёнок';
          final familyRole = childData['familyRole']?.toString() ?? 'Ребёнок';
          final childBirth = childData['birthDate']?.toString() ?? '';
          final childAvatar = childData['avatarHash']?.toString() ?? '';
          final bool isLinked = childData['isLinked'] == true;
          final bool isOnline = isLinked && isChildOnline(childData);

          final Color borderColor = !isLinked
              ? Colors.orange
              : (isOnline ? Colors.green : Colors.redAccent);

          return ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: UserAvatarWidget(
              avatarBase64: childAvatar,
              radius: 19,
              fallbackIcon: isLinked ? Icons.child_care : Icons.hourglass_top,
              fallbackBackgroundColor:
                  isLinked ? Colors.purple.shade50 : Colors.orange.shade50,
              fallbackIconColor:
                  isLinked ? Colors.purple : Colors.orange.shade800,
              borderWidth: 2.5,
              borderColor: borderColor,
              showShadow: false,
            ),
            title: Text(
              '$familyRole $childName',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _textPrimary,
              ),
            ),
            subtitle: Text(
              isLinked
                  ? (childBirth.isNotEmpty
                      ? 'Дата рождения: $childBirth'
                      : 'Дата рождения не указана')
                  : 'Ожидает привязки...',
              style: TextStyle(
                fontSize: 12,
                color: isLinked ? _textSecondary : Colors.orange.shade800,
                fontWeight: isLinked ? FontWeight.normal : FontWeight.w500,
              ),
            ),
            trailing: const Icon(
              Icons.chevron_right,
              color: Colors.grey,
            ),
            onTap: () {
              if (isLinked) {
                onLinkedChildTap(childId, childName);
              } else {
                onUnlinkedChildTap(childId, childName);
              }
            },
          );
        }),
        _buildAddMemberActions(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FolderCardShell(
      key: shellKey,
      initiallyExpanded: initiallyExpanded,
      initiallyLocked: initiallyLocked,
      onLockChanged: onLockChanged,
      navTopPadding: 6.0,
      navBottomPadding: 6.0,
      header: _buildHeader(),
      body: _buildBody(),
      nav: _buildNav(),
    );
  }
}