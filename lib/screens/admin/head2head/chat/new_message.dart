import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

class NewMessage extends StatefulWidget {
  const NewMessage({super.key});

  @override
  State<NewMessage> createState() => _NewMessageState();
}

class _NewMessageState extends State<NewMessage> {
  final User? user = FirebaseAuth.instance.currentUser;
  DatabaseReference db = FirebaseDatabase.instance.ref('_head2head/game1/chat');
  var _enteredMessage = '';
  final TextEditingController _newMesssageController = TextEditingController();

  void _sendMessage() {
    FocusScope.of(context).unfocus();
    db.push().set({
      'created': DateTime.now().toString(),
      'message': _enteredMessage,
      'uid': user!.uid,
      'displayName': user!.displayName,
    });
    _newMesssageController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16, top: 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _newMesssageController,
              decoration: const InputDecoration(label: Text('Message...')),
              onChanged: ((value) {
                setState(() {
                  _enteredMessage = value;
                });
              }),
            ),
          ),
          IconButton(
            onPressed: _enteredMessage.trim().isEmpty ? null : _sendMessage,
            icon: const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}
