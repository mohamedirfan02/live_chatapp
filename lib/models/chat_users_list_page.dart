import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:live_chatapp/auth_service.dart';
import 'package:live_chatapp/chat_screen.dart';
import 'package:live_chatapp/signin_page.dart';


class ChatUsersPage extends StatefulWidget {
  final String? currentUserEmail;
  const ChatUsersPage({super.key, this.currentUserEmail});

  @override
  State<ChatUsersPage> createState() => _ChatUsersPageState();
}

class _ChatUsersPageState extends State<ChatUsersPage> {
  void _logout() async {
    await AuthService().signOut();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => SignInPage()),
          (route) => false,
    );
  }

  String _generateChatId(String uid1, String uid2) {
    return uid1.hashCode <= uid2.hashCode ? '$uid1-$uid2' : '$uid2-$uid1';
  }


  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: Text("Chats", style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [IconButton(icon: Icon(Icons.logout), onPressed: _logout)],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return Center(child: CircularProgressIndicator());

          final users = snapshot.data!.docs.where((d) => d.id != currentUid).toList();

          return ListView.builder(
            itemCount: users.length,
            padding: EdgeInsets.symmetric(vertical: 8),
            itemBuilder: (context, i) {
              final data = users[i].data()! as Map<String, dynamic>;
              return InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      peerUid: users[i].id,
                      peerName: data['name'] ?? '',
                      currentUserEmail: widget.currentUserEmail,
                    ),
                  ),
                ),
                child: Card(
                  elevation: 2,
                  margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: Colors.grey[300],
                          child: Text(
                            (data['name'] ?? 'U')[0].toUpperCase(),
                            style: TextStyle(fontSize: 20, color: Colors.white),
                          ),
                        ),
                        SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(data['name'] ?? 'No name',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              SizedBox(height: 4),
                              Text(data['email'] ?? '',
                                  style: TextStyle(color: Colors.grey[600], fontSize: 14)),
                            ],
                          ),
                        ),
                        // Unread badge placeholder
                        StreamBuilder<QuerySnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('chats/${_generateChatId(currentUid!, users[i].id)}/messages')
                              .where('sender', isNotEqualTo: widget.currentUserEmail)
                              .where('seen', isEqualTo: false)
                              .snapshots(),
                          builder: (context, msgSnap) {
                            final unread = msgSnap.data?.docs.length ?? 0;
                            return unread > 0
                                ? Container(
                              padding: EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '$unread',
                                style: TextStyle(color: Colors.white, fontSize: 12),
                              ),
                            )
                                : SizedBox.shrink();
                          },
                        ),


                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: Icon(Icons.chat),
        onPressed: () {
          // triggers "start new chat" action or friend picker
        },
      ),
    );
  }
}
