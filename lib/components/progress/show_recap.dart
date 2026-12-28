import 'package:dgputt/components/progress/recap_dialog.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/screens/recap/year_recap_screen.dart';
import 'package:flutter/widgets.dart';

/// Shows [recap] the way its period calls for: a year as full-screen pages, a
/// day or a month as a popup. Completes when it is closed.
Future<void> showRecap(BuildContext context, Recap recap) => recap.year == null
    ? RecapDialog.show(context, recap)
    : YearRecapScreen.show(context, recap);
