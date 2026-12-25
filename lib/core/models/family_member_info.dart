// lib/features/widgets/family_member_info.dart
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