import 'package:dgputt/utils/super_admin.dart';

/// Featured single events are managed by the super admins; the UIDs live in
/// [superAdminIds] so they are not maintained in two places.
const Set<String> singleEventFeatureAdminIds = superAdminIds;

bool canManageSingleEventFeatured(String? userId) => isSuperAdmin(userId);
