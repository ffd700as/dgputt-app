import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class RequestsCard extends StatefulWidget {
  // final AsyncSnapshot<QuerySnapshot<Object?>>? snapshot;
  final String? title;
  final IconData? leading;
  final Color? leadingColor;
  final String? dbRef;

  const RequestsCard({
    super.key,
    // this.snapshot,
    this.title,
    this.leading,
    this.leadingColor,
    this.dbRef,
  });

  @override
  State<RequestsCard> createState() => _RequestsCardState();
}

class _RequestsCardState extends State<RequestsCard> {
  /// Stores fetched round counts for each user to prevent unnecessary re-fetching.
  Map<String, Future<int>> roundCounts = {};

  /// Fetches the round count for a user from Firebase Realtime Database.
  Future<int> _fetchUserRounds(String userId) async {
    final ref = FirebaseDatabase.instance
        .ref()
        .child('_totalStats')
        .child('user')
        .child(userId)
        .child('rounds');

    final snapshot = await ref.get(); // Fetch data only once
    final val = snapshot.value;

    return (val is int) ? val : 0; // Return 0 if the value is null or invalid
  }

  /// Calls the deleteUser Cloud Function with uid & email
  Future<void> _callDeleteUser(
    BuildContext context,
    String uid,
    String email,
  ) async {
    final callable = FirebaseFunctions.instance.httpsCallable('deleteUser');
    showLoadingDialog(
      context: context,
      title: 'Deleting User',
      spinnerColor: context.appColors.error,
    );
    try {
      final result = await callable.call({'uid': uid, 'email': email});

      if (result.data != null && result.data['success'] == true) {
        debugPrint('User deleted & email sent successfully.');
        if (context.mounted) {
          showSuccessSnackbar(
            'Success',
            'User $email deleted successfully.',
            context,
          );
        }
      } else {
        debugPrint('Unexpected deleteUser response: ${result.data}');
        if (context.mounted) {
          showErrorSnackbar(
            'Ooops...',
            'Unexpected response: ${result.data}',
            context,
          );
        }
      }
    } catch (e) {
      debugPrint('Error calling deleteUser: $e');
      if (context.mounted) {
        showErrorSnackbar('Ooops...', 'Error deleting user: $e', context);
      }
    } finally {
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  /// Shows a confirmation dialog before actually deleting the user
  Future<bool> _showConfirmationDialog(
    BuildContext context,
    String email,
  ) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: AppText.heading2('Confirm Deletion', context: context),
            content: Text('Are you sure you want to delete user $email?'),
            actions: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextButton(
                    child: AppText.body('Cancel', fontWeight: FontWeight.bold),
                    onPressed: () => Navigator.of(ctx).pop(false),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: context.appColors.error,
                    ),
                    child: AppText.body(
                      'Delete',
                      fontWeight: FontWeight.bold,
                      color: context.appColors.onSecondary,
                    ),
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final Stream<QuerySnapshot> deleteRequestsStream = FirebaseFirestore
        .instance
        .collection('DeleteRequests')
        .where('handled', isEqualTo: false)
        .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: deleteRequestsStream,
      builder: (context, requestSnapshot) {
        if (!requestSnapshot.hasData) {
          return Container();
        }

        return Card(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8.0),
            child: ExpansionTile(
              textColor: context.appColors.textPrimary,
              backgroundColor: context.appColors.surface,
              collapsedBackgroundColor: context.appColors.surface,
              collapsedShape: Border.all(color: Colors.transparent),
              shape: Border.all(color: Colors.transparent),
              leading: Icon(
                widget.leading,
                color: widget.leadingColor,
                size: 30,
              ),
              title: AppText.body(widget.title ?? 'Delete Requests'),
              trailing: Text(
                requestSnapshot.data!.size.toString(),
                style: requestSnapshot.data!.size > 0
                    ? context.appText.body
                          .copyWith(fontWeight: FontWeight.bold)
                          .copyWith(color: context.appColors.error)
                    : context.appText.body
                          .copyWith(fontWeight: FontWeight.bold)
                          .copyWith(color: context.appColors.success),
              ),
              children: [
                SingleChildScrollView(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: context.appColors.error,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    height: requestSnapshot.data!.size == 1
                        ? 80
                        : requestSnapshot.data!.size > 1
                        ? 160
                        : 0,
                    child: ListView(
                      children: requestSnapshot.data!.docs.map((
                        DocumentSnapshot doc,
                      ) {
                        Map<String, dynamic> data =
                            doc.data() as Map<String, dynamic>;

                        final String uid = data['uid'] ?? '';
                        final String email = data['email'] ?? 'No Email';
                        final String displayName =
                            data['displayName'] ?? 'No Name';

                        return Column(
                          children: [
                            ListTile(
                              title: SelectableText(
                                displayName,
                                style: context.appText.body.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SelectableText(
                                    email,
                                    style: context.appText.bodySmall,
                                  ),

                                  /// **Fetch rounds only when ExpansionTile expands**
                                  FutureBuilder<int>(
                                    future: roundCounts[uid] ??=
                                        _fetchUserRounds(uid),
                                    builder: (context, roundsSnap) {
                                      if (roundsSnap.connectionState ==
                                          ConnectionState.waiting) {
                                        return AppText.body(
                                          'Loading rounds...',
                                          context: context,
                                        );
                                      } else if (roundsSnap.hasError) {
                                        return Text(
                                          'Error: ${roundsSnap.error}',
                                        );
                                      } else {
                                        return AppText.bodySmall(
                                          'Total Rounds: ${roundsSnap.data}',
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: () async {
                                      // 1) Ask user for confirmation
                                      bool confirmed =
                                          await _showConfirmationDialog(
                                            context,
                                            email,
                                          );
                                      if (!confirmed) return;

                                      // 2) Mark request as handled in Firestore
                                      await FirebaseFirestore.instance
                                          .collection(widget.dbRef!)
                                          .doc(uid)
                                          .update({'handled': true});

                                      // 3) Call the Cloud Function to finalize delete & send email
                                      if (context.mounted) {
                                        await _callDeleteUser(
                                          context,
                                          uid,
                                          email,
                                        );
                                      }
                                    },
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.delete,
                                          color: context.appColors.error,
                                        ),
                                        AppText.label('Delete'),
                                      ],
                                    ),
                                  ),

                                  const HorizontalGap.medium(),

                                  // New "Cancel Request" button
                                  InkWell(
                                    onTap: () async {
                                      await FirebaseFirestore.instance
                                          .collection(widget.dbRef!)
                                          .doc(uid)
                                          .update({'handled': true});

                                      if (context.mounted) {
                                        showSuccessSnackbar(
                                          'Canceled',
                                          'Delete request canceled for user $email',
                                          context,
                                        );
                                      }
                                    },
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.cancel,
                                          color: context.appColors.success,
                                        ),
                                        AppText.label('Cancel'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
