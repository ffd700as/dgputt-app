import 'package:dgputt/screens/admin/head2head/chat/message_bubble.dart';
import 'package:dgputt/services/time/time_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/widgets.dart';

class Messages extends StatelessWidget {
  const Messages({super.key});

  @override
  Widget build(BuildContext context) {
    DatabaseReference db = FirebaseDatabase.instance.ref(
      '_head2head/game1/chat',
    );
    final User? user = FirebaseAuth.instance.currentUser;
    final timeService = TimeService();

    return Expanded(
      child: StreamBuilder(
        stream: db.onValue,
        builder: (BuildContext context, AsyncSnapshot snapshot) {
          if (snapshot.hasData) {
            // the data as a map
            Map data = snapshot.data!.snapshot.value;

            // an empty list to store the messages in
            List messages = [];

            // add each element from data in messages with the autoID as id
            data.forEach((index, data) => messages.add({'id': index, ...data}));

            // create a copy of messages for sorting
            List sortedMessages = List.of(messages);

            // sort the messages from oldest to newest
            sortedMessages.sort((a, b) {
              return -a['created'].compareTo(b['created']);
            });
            return ListView.builder(
              reverse: true,
              itemCount: messages.length,
              itemBuilder: (context, index) {
                return MessageBubble(
                  message: sortedMessages[index]['message'],
                  isMe: user!.uid == sortedMessages[index]['uid']
                      ? true
                      : false,
                  displayName: sortedMessages[index]['displayName'],
                  dateTime: timeService.returnDateAndTime(
                    DateTime.parse(sortedMessages[index]['created']),
                  ),
                );
              },
            );
          }
          return Container();
        },
      ),
    );
    // Center(
    //   child: TextButton(
    //     onPressed: () async {
    //       try {
    //         db.push().set({
    //           'created': DateTime.now().toString(),
    //           'message': 'Welcome to the chat',
    //           'uid': 'system',
    //           'displayName': 'dgputt'
    //         },
    //        );
    //       } catch (e) {
    //         print(e);
    //       }
    //     },
    //     child: Text('Set up DB'),
    //   ),
    // );
  }
}
