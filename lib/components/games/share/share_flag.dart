import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// The player's nationality flag for a share card, or an empty string.
///
/// The profile provider fills `country` from an async fetch, so a surface
/// should load this when it opens rather than when it is shared.
Future<String> loadShareFlag(BuildContext context) async {
  final profileCountry = context.read<ProfileProvider>().country;
  final country = (profileCountry != null && profileCountry.isNotEmpty)
      ? profileCountry
      : await DbService().fetchUserCountry();
  return getCountryFlag(country ?? '');
}
