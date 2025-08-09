// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:flutter/material.dart';
// import 'auth_service.dart';
// import 'models/chat_message.dart';
// import 'signin_page.dart';
//
// class HomePage extends StatefulWidget {
//   final String? userEmail;
//
//   const HomePage({super.key, this.userEmail});
//
//   @override
//   State<HomePage> createState() => _HomePageState();
// }
//
// class _HomePageState extends State<HomePage> {
//   final _messageController = TextEditingController();
//   final _scrollController = ScrollController();
//
//
//   void _sendMessage() {
//     final text = _messageController.text.trim();
//     if (text.isNotEmpty) {
//       final currentUser = FirebaseAuth.instance.currentUser;
//       FirebaseFirestore.instance.collection('messages').add({
//         'text': text,
//         'sender': currentUser?.displayName ?? currentUser?.email ?? 'Unknown',
//         'timestamp': FieldValue.serverTimestamp(),
//       });
//       _messageController.clear();
//       _scrollToBottom();
//     }
//   }
//
//
//   void _scrollToBottom() {
//     Future.delayed(Duration(milliseconds: 300), () {
//       if (_scrollController.hasClients) {
//         _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
//       }
//     });
//   }
//
//   void _logout() async {
//     await AuthService().signOut();
//     Navigator.pushAndRemoveUntil(
//       context,
//       MaterialPageRoute(builder: (_) => SignInPage()),
//           (route) => false,
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: Text("Live Chat"),
//         actions: [
//           IconButton(icon: Icon(Icons.logout), onPressed: _logout),
//         ],
//       ),
//       body: Column(
//         children: [
//           Expanded(
//             child: StreamBuilder<QuerySnapshot>(
//               stream: FirebaseFirestore.instance
//                   .collection('messages')
//                   .orderBy('timestamp')
//                   .snapshots(),
//               builder: (context, snapshot) {
//                 if (!snapshot.hasData) return Center(child: CircularProgressIndicator());
//
//                 final messages = snapshot.data!.docs.map((doc) {
//                   final data = doc.data() as Map<String, dynamic>;
//                   return ChatMessage.fromMap(data, doc.id);
//
//                 }).toList();
//
//                 return ListView.builder(
//                   controller: _scrollController,
//                   itemCount: messages.length,
//                   itemBuilder: (context, index) {
//                     final msg = messages[index];
//                     final isMe = msg.sender == widget.userEmail;
//                     return Align(
//                       alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
//                       child: Container(
//                         margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
//                         padding: EdgeInsets.all(12),
//                         decoration: BoxDecoration(
//                           color: isMe ? Colors.blue[300] : Colors.grey[300],
//                           borderRadius: BorderRadius.circular(12),
//                         ),
//                         child: Column(
//                           crossAxisAlignment:
//                           isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
//                           children: [
//                             Text(
//                               msg.sender,
//                               style: TextStyle(fontSize: 12, color: Colors.black54),
//                             ),
//                             Text(msg.text ?? ''),
//                           ],
//                         ),
//                       ),
//                     );
//                   },
//                 );
//               },
//             ),
//           ),
//           Divider(height: 1),
//           Container(
//             padding: EdgeInsets.symmetric(horizontal: 8),
//             color: Colors.white,
//             child: Row(
//               children: [
//                 Expanded(
//                   child: TextField(
//                     controller: _messageController,
//                     decoration: InputDecoration(
//                       hintText: "Type a message...",
//                       border: InputBorder.none,
//                     ),
//                     onSubmitted: (_) => _sendMessage(),
//                   ),
//                 ),
//                 IconButton(
//                   icon: Icon(Icons.send),
//                   onPressed: _sendMessage,
//                   color: Colors.blue,
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
