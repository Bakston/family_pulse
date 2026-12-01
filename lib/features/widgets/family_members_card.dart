import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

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
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 6,
      color: Colors.white.withValues(alpha: 0.92),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Моя семья',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const Divider(),
            if (currentUid.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              )
            else ...[
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: UserAvatarWidget(
                  avatarBase64: myAvatarHash,
                  radius: 19,
                  fallbackIcon: Icons.person,
                  fallbackBackgroundColor: Colors.blue.shade50,
                  fallbackIconColor: Colors.blue,
                  borderWidth: 2.5,
                  borderColor: Colors.green,
                ),
                title: Text(
                  '$myRole $myName (Вы)',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  myBirthDate.isNotEmpty
                      ? 'Дата рождения: $myBirthDate'
                      : 'Дата рождения не указана',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: Colors.blueGrey,
                ),
                onTap: onOpenMyProfile,
              ),
              if (hasSecondParent && linkedParentUid != null)
                StreamBuilder<DatabaseEvent>(
                  stream: FirebaseDatabase.instance
                      .ref('users/$linkedParentUid')
                      .onValue,
                  builder: (context, partnerSnapshot) {
                    if (!partnerSnapshot.hasData ||
                        partnerSnapshot.data!.snapshot.value == null) {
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

                    final partnerData = Map<dynamic, dynamic>.from(
                      partnerSnapshot.data!.snapshot.value as Map,
                    );
                    final partnerName =
                        partnerData['name']?.toString() ?? 'Родитель';
                    final partnerRole =
                        partnerData['familyRole']?.toString() ?? 'Родитель';
                    final partnerBirth =
                        partnerData['birthDate']?.toString() ?? '';
                    final partnerAvatar =
                        partnerData['avatarHash']?.toString() ?? '';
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
                        borderColor:
                            isPartnerOnline ? Colors.green : Colors.redAccent,
                      ),
                      title: Text(
                        '$partnerRole $partnerName',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        partnerBirth.isNotEmpty
                            ? 'Дата рождения: $partnerBirth'
                            : 'Дата рождения не указана',
                        style: const TextStyle(fontSize: 12),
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
                final familyRole =
                    childData['familyRole']?.toString() ?? 'Ребёнок';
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
                    fallbackIcon:
                        isLinked ? Icons.child_care : Icons.hourglass_top,
                    fallbackBackgroundColor: isLinked
                        ? Colors.purple.shade50
                        : Colors.orange.shade50,
                    fallbackIconColor:
                        isLinked ? Colors.purple : Colors.orange.shade800,
                    borderWidth: 2.5,
                    borderColor: borderColor,
                  ),
                  title: Text(
                    '$familyRole $childName',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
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
                      color: isLinked ? Colors.black54 : Colors.orange.shade800,
                      fontWeight:
                          isLinked ? FontWeight.normal : FontWeight.w500,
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
            ],
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: Colors.blue.shade700,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.child_care),
              label: const Text(
                'ДОБАВИТЬ РЕБЁНКА',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: onAddChildTap,
            ),
            if (!hasSecondParent) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: Colors.blue.shade800,
                  side: BorderSide(
                    color: Colors.blue.shade200,
                    width: 1.4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.person_add),
                label: const Text(
                  'ВТОРОЙ РОДИТЕЛЬ',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: onAddSecondParentTap,
              ),
            ],
          ],
        ),
      ),
    );
  }
}