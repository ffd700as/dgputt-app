import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> tryRequestReview() async {
  final String uid = FirebaseAuth.instance.currentUser!.uid;
  final DatabaseReference dbRef = FirebaseDatabase.instance.ref(
    '_dgputt2/$uid',
  );
  int rounds = 0;

  bool reviewRequested;
  SharedPreferences prefs = await SharedPreferences.getInstance();
  bool? reviewRequestedFromPrefs = prefs.getBool('reviewRequested');
  if (reviewRequestedFromPrefs != null) {
    reviewRequested = reviewRequestedFromPrefs;
  } else {
    reviewRequested = false;
  }

  await dbRef.get().then((DataSnapshot snapshot) {
    Map? data = snapshot.value as Map<dynamic, dynamic>?;
    List item = [];
    if (data == null) {
      return;
    } else {
      data.forEach((key, value) {
        item.add({'putts': value['putts']});
      });
      rounds = item.length;
    }
  });

  final InAppReview inAppReview = InAppReview.instance;

  if (await inAppReview.isAvailable()) {
    if ((rounds == 5 && reviewRequested == false) ||
        (rounds > 5 && reviewRequested == false)) {
      Future.delayed(const Duration(seconds: 1), () {
        inAppReview.requestReview();
        prefs.setBool('reviewRequested', true);
      });
    }
  }
}
