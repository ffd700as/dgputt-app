/// The two accounts that may reach in-development tooling and the
/// admin-only controls layered over shipped features.
///
/// Kept in one place so adding or removing a super admin reaches every gate
/// at once, rather than drifting between per-feature copies of the list.
const Set<String> superAdminIds = <String>{
  'LvbYJaD4w3Uu3hCkfDQSQMvhdcA3',
  '2D2S7JrrhrVro16Rs2pIkGP5H8G3',
};

/// Whether [userId] is a super admin. Gates on the Firebase UID rather than
/// the email, which is absent for Apple private-relay sign-ins.
bool isSuperAdmin(String? userId) =>
    userId != null && superAdminIds.contains(userId);
