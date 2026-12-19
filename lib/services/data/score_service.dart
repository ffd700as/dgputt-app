import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/models/round.dart';
// import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

class ScoreService {
  final db = FirebaseFirestore.instance.collection('Putts');
  // final String uid = FirebaseAuth.instance.currentUser.uid;

  Future addAndUpdatePutts(Round round, BuildContext? context) async {
    final String year = DateTime.now().year.toString();
    final String month = DateTime.now().month.toString();
    final String today = DateTime.now().day.toString();

    try {
      final dbTotals = db.doc(round.uid);
      final dbYearTotals = dbTotals.collection(year).doc('totals');
      final dbMonth = dbTotals.collection(year).doc(month);

      int? pb;
      // initialize PB
      await dbTotals.get().then(
        (snapshot) => {
          if (snapshot.data()!.containsKey(
            round.game!.toLowerCase() + round.dst!,
          ))
            {pb = snapshot.get('${round.game!.toLowerCase()}${round.dst!}.pb')}
          else
            {
              if (round.game == 'Hundred' || round.game == 'runsjo')
                {pb = round.putts}
              else
                pb = round.score,
            },
        },
      );

      final dataFields = {
        'rounds': FieldValue.increment(1),
        'putts': FieldValue.increment(round.putts!),
        'hits': FieldValue.increment(round.hits!),
        'hitsPerDst': {
          '0': FieldValue.increment(round.hitsPerDst![0]),
          '1': FieldValue.increment(round.hitsPerDst![1]),
          '2': FieldValue.increment(round.hitsPerDst![2]),
          '3': FieldValue.increment(round.hitsPerDst![3]),
          '4': FieldValue.increment(round.hitsPerDst![4]),
          '5': FieldValue.increment(round.hitsPerDst![5]),
          '6': FieldValue.increment(round.hitsPerDst![6]),
          '7': FieldValue.increment(round.hitsPerDst![7]),
          '8': FieldValue.increment(round.hitsPerDst![8]),
          '9': FieldValue.increment(round.hitsPerDst![9]),
          '10': FieldValue.increment(round.hitsPerDst![10]),
          '11': FieldValue.increment(round.hitsPerDst![11]),
        },
        'puttsPerDst': {
          '0': FieldValue.increment(round.puttsPerDst![0]),
          '1': FieldValue.increment(round.puttsPerDst![1]),
          '2': FieldValue.increment(round.puttsPerDst![2]),
          '3': FieldValue.increment(round.puttsPerDst![3]),
          '4': FieldValue.increment(round.puttsPerDst![4]),
          '5': FieldValue.increment(round.puttsPerDst![5]),
          '6': FieldValue.increment(round.puttsPerDst![6]),
          '7': FieldValue.increment(round.puttsPerDst![7]),
          '8': FieldValue.increment(round.puttsPerDst![8]),
          '9': FieldValue.increment(round.puttsPerDst![9]),
          '10': FieldValue.increment(round.puttsPerDst![10]),
          '11': FieldValue.increment(round.puttsPerDst![11]),
        },
        'pb':
            (round.game == 'Hundred' || round.game == 'runsjo') &&
                round.putts! < pb!
            ? round.putts
            : (round.game != 'Hundred' && round.game != 'runsjo') &&
                  round.score! > pb!
            ? round.score
            : pb,
        'totalScore': FieldValue.increment(round.score!),
        'perfectScores': round.hits! / round.putts! == 1
            ? FieldValue.increment(1)
            : FieldValue.increment(0),
      };

      final emptyDataFields = {
        'rounds': 0,
        'putts': 0,
        'hits': 0,
        'hitsPerDst': {
          '0': 0,
          '1': 0,
          '2': 0,
          '3': 0,
          '4': 0,
          '5': 0,
          '6': 0,
          '7': 0,
          '8': 0,
          '9': 0,
          '10': 0,
          '11': 0,
        },
        'puttsPerDst': {
          '0': 0,
          '1': 0,
          '2': 0,
          '3': 0,
          '4': 0,
          '5': 0,
          '6': 0,
          '7': 0,
          '8': 0,
          '9': 0,
          '10': 0,
          '11': 0,
        },
        'pb': 0,
        'totalScore': 0,
        'perfectScores': 0,
      };

      final dbFields = {
        'totals': {
          'all': dataFields,
          if (round.tags!.isNotEmpty) 'withTags': dataFields,
          if (round.tags!.isEmpty) 'withoutTags': dataFields,
        },
        round.game!.toLowerCase() + round.dst!: dataFields,
        'updated': DateTime.now(),
      };

      final dbEmptyFields = {
        'totals': {
          'all': emptyDataFields,
          'withTags': emptyDataFields,
          'withoutTags': emptyDataFields,
        },
      };

      // setting all fields
      await dbTotals.get().then(
        (snapshot) => {
          if (snapshot.data()!.containsKey('totals') == false)
            {
              dbTotals.set(dbEmptyFields),
              dbYearTotals.set(dbEmptyFields),
              dbMonth.set(dbEmptyFields),
            },
        },
      );

      // update totals: total - year - month - week - day
      await dbTotals.set(dbFields, SetOptions(merge: true));
      await dbYearTotals.set(dbFields, SetOptions(merge: true));
      await dbMonth.set(dbFields, SetOptions(merge: true));

      await dbYearTotals.get().then(
        (snapshot) => {
          if (snapshot.data()!.keys.contains('monthly') == false)
            {
              dbYearTotals.set({
                'monthly': {
                  '1': emptyDataFields,
                  '2': emptyDataFields,
                  '3': emptyDataFields,
                  '4': emptyDataFields,
                  '5': emptyDataFields,
                  '6': emptyDataFields,
                  '7': emptyDataFields,
                  '8': emptyDataFields,
                  '9': emptyDataFields,
                  '10': emptyDataFields,
                  '11': emptyDataFields,
                  '12': emptyDataFields,
                },
              }, SetOptions(merge: true)),
            },
        },
      );

      await dbYearTotals.set({
        'monthly': {month: dataFields},
      }, SetOptions(merge: true));

      await dbMonth.get().then(
        (snapshot) => {
          if (snapshot.data()!.keys.contains('daily') == false)
            {
              dbMonth.set({
                'daily': {
                  '1': emptyDataFields,
                  '2': emptyDataFields,
                  '3': emptyDataFields,
                  '4': emptyDataFields,
                  '5': emptyDataFields,
                  '6': emptyDataFields,
                  '7': emptyDataFields,
                  '8': emptyDataFields,
                  '9': emptyDataFields,
                  '10': emptyDataFields,
                  '11': emptyDataFields,
                  '12': emptyDataFields,
                  '13': emptyDataFields,
                  '14': emptyDataFields,
                  '15': emptyDataFields,
                  '16': emptyDataFields,
                  '17': emptyDataFields,
                  '18': emptyDataFields,
                  '19': emptyDataFields,
                  '20': emptyDataFields,
                  '21': emptyDataFields,
                  '22': emptyDataFields,
                  '23': emptyDataFields,
                  '24': emptyDataFields,
                  '25': emptyDataFields,
                  '26': emptyDataFields,
                  '27': emptyDataFields,
                  '28': emptyDataFields,
                  '29': emptyDataFields,
                  '30': emptyDataFields,
                  '31': emptyDataFields,
                },
              }, SetOptions(merge: true)),
            },
        },
      );

      await dbMonth.set({
        'daily': {today: dataFields},
      }, SetOptions(merge: true));

      // update tags
      if (round.tags!.isNotEmpty) {
        for (var tag in round.tags!) {
          dbTotals.set({
            'tags': {tag.toLowerCase(): dataFields},
          }, SetOptions(merge: true));
        }
      }

      DatabaseReference newRoundRef = FirebaseDatabase.instance
          .ref('_dgputt2/${round.uid}')
          .push();
      // save round
      var date = DateTime.now();
      await newRoundRef.set({
        'game': round.game!.toLowerCase() + round.dst!,
        'score': round.score,
        'putts': round.putts,
        'hits': round.hits,
        'hitsPerDst': round.hitsPerDst,
        'puttsPerDst': round.puttsPerDst,
        'tags': round.tags,
        'dateTime': date.toIso8601String(),
        'dateTimeUtc': date.toUtc().toIso8601String(),
      });

      // count round
      DatabaseReference countRoundRef = FirebaseDatabase.instance
          .ref('_dgputt2/_rounds')
          .push();
      await countRoundRef.set({
        'game': round.game!.toLowerCase() + round.dst!,
        'score': round.score,
        'putts': round.putts,
        'hits': round.hits,
        'hitsPerDst': round.hitsPerDst,
        'puttsPerDst': round.puttsPerDst,
        'tags': round.tags,
        'dateTime': date.toIso8601String(),
        'dateTimeUtc': date.toUtc().toIso8601String(),
        'user': round.uid,
      });
    } catch (e) {
      await FirebaseCrashlytics.instance.recordError(
        e,
        StackTrace.current,
        reason: '$e',
      );
      throw Exception(e);
    }
  }

  /*   Future<void> deleteData() async {
    final dbTotals = db.doc(uid);
    try {
      await dbTotals.delete();
      await dbTotals.collection('2022').doc('totals').delete();
      for (var i = 1; i < 13; i++) {
        await dbTotals.collection('2022').doc(i.toString()).delete();
      }
      dbTotals.set({'created': DateTime.now()});
      showSuccessSnackbar('Success', 'Your putting data has been deleted', 2);
    } catch (e) {
      print(e);
      showErrorSnackbar('An error occured', e.message);
    }
  } */
}
