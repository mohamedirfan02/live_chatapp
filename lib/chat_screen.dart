
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class ChatScreen extends StatefulWidget {
  final String peerUid;
  final String peerName;
  final String? currentUserEmail;

  const ChatScreen({
    super.key,
    required this.peerUid,
    required this.peerName,
    this.currentUserEmail,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {

  late final LifecycleEventHandler _lifecycleObserver;
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  late final String _chatId;
  late AudioRecorder _recorder;
  late AudioPlayer _player;
  bool _isRecording = false;
  bool _isRecorderReady = false;
  bool _isSendingVoice = false;
  bool _isSendingMedia = false;
  String? _currentlyPlayingMsgId;
  StreamSubscription? _seenSubscription;
  String? _activeAudioMsgId;


  @override
  void initState() {
    super.initState();
    final currentUid = FirebaseAuth.instance.currentUser!.uid;
    final peerUid = widget.peerUid;
    _updateUserStatus(true);

     _lifecycleObserver = LifecycleEventHandler(
      detachedCallBack: () async => _updateUserStatus(false),
      resumeCallBack: () async => _updateUserStatus(true),
    );


    WidgetsBinding.instance.addObserver(_lifecycleObserver);

    _recorder = AudioRecorder();
    _player = AudioPlayer();

    // Add listener for audio playback state
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed || !state.playing) {
        setState(() => _currentlyPlayingMsgId = null);
      }
    });


    _chatId = currentUid.hashCode <= peerUid.hashCode
        ? '$currentUid-$peerUid'
        : '$peerUid-$currentUid';

    _markMessagesAsSeen();
    _initRecorder();
  }

  @override
  void dispose() {
    _updateUserStatus(false);
    WidgetsBinding.instance.removeObserver(_lifecycleObserver);
    _seenSubscription?.cancel(); // Cancel listener
    _recorder.dispose();
    _player.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _updateUserStatus(bool isOnline) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'isOnline': isOnline,
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _initRecorder() async {
    try {
      final hasPermission = await _recorder.hasPermission();
      setState(() => _isRecorderReady = hasPermission);
      print("Recorder permission: $hasPermission");
    } catch (e) {
      print("Error checking recorder permission: $e");
      setState(() => _isRecorderReady = false);
    }
  }

  Future<void> _toggleRecord() async {
    try {
      if (_isRecording) {
        // Stop recording
        final path = await _recorder.stop();
        setState(() => _isRecording = false);

        if (path != null) {
          print("Recording saved to: $path");
          setState(() => _isSendingVoice = true);
          await _sendVoiceMessageAlternative(path);
          setState(() => _isSendingVoice = false);
        }
      } else {
        // Start recording
        if (!_isRecorderReady) {
          final hasPermission = await _recorder.hasPermission();
          if (!hasPermission) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Microphone permission denied")),
            );
            return;
          }
        }

        final tempDir = await getTemporaryDirectory();
        final path = '${tempDir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

        await _recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: path,
        );

        setState(() => _isRecording = true);
        print("Recording started: $path");
      }
    } catch (e) {
      print("Error in _toggleRecord: $e");
      setState(() {
        _isRecording = false;
        _isSendingVoice = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Recording error: ${e.toString()}")),
      );
    }
  }

  // Voice message method - Store audio as base64 in Firestore
  Future<void> _sendVoiceMessageAlternative(String filePath) async {
    try {
      File audio = File(filePath);
      if (!audio.existsSync()) {
        print("Audio file does not exist: $filePath");
        throw Exception("Audio file not found");
      }

      final fileSize = await audio.length();
      print("File size: $fileSize bytes");

      // Check file size limit (Firestore has 1MB limit per document)
      if (fileSize > 500000) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Voice message too long. Keep it under 30 seconds.")),
        );
        return;
      }

      // Read file as bytes and convert to base64
      final bytes = await audio.readAsBytes();
      final base64Audio = base64Encode(bytes);

      print("Audio converted to base64, length: ${base64Audio.length}");

      // Save message to Firestore with base64 audio data
      await FirebaseFirestore.instance
          .collection('chats/$_chatId/messages')
          .add({
        'type': 'audio',
        'audioData': base64Audio,
        'sender': widget.currentUserEmail,
        'timestamp': FieldValue.serverTimestamp(),
        'seen': false,
      });

      print("Voice message sent successfully");

      // Clean up temp file
      try {
        await audio.delete();
        print("Temp file deleted");
      } catch (e) {
        print("Error deleting temp file: $e");
      }
    } catch (e) {
      print("Error sending voice message: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to send voice message: ${e.toString()}")),
      );
      rethrow;
    }
  }

  Future<void> _playVoiceMessageAlternative(String base64Audio, String msgId) async {
    try {
      final bytes = base64Decode(base64Audio);
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/temp_audio_$msgId.m4a');

      await tempFile.writeAsBytes(bytes);

      await _player.setFilePath(tempFile.path);
      await _player.play();
    } catch (e) {
      if (_activeAudioMsgId == msgId) {
        setState(() => _currentlyPlayingMsgId = null);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to play voice message")),
      );
    }
  }



  // NEW: Media picker method using base64 storage
  Future<void> _pickMedia(ImageSource source, {required bool isVideo}) async {
    try {
      setState(() => _isSendingMedia = true);

      final picker = ImagePicker();
      final picked = await (isVideo
          ? picker.pickVideo(source: source)
          : picker.pickImage(source: source, imageQuality: 50)); // Reduced quality for smaller size

      if (picked != null) {
        final file = File(picked.path);
        print("Picked file exists: ${file.existsSync()}");

        if (!file.existsSync()) {
          throw Exception("File not found at path: ${picked.path}");
        }

        final fileSize = await file.length();
        print("File size: $fileSize bytes");

        // Check file size limits (more restrictive for images/videos)
        final maxSize = isVideo ? 2000000 : 800000; // 2MB for video, 800KB for images
        if (fileSize > maxSize) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isVideo
                  ? "Video too large. Please choose a shorter video."
                  : "Image too large. Please choose a smaller image."),
            ),
          );
          return;
        }

        // Read file as bytes and convert to base64
        final bytes = await file.readAsBytes();
        final base64Data = base64Encode(bytes);

        print("${isVideo ? 'Video' : 'Image'} converted to base64, length: ${base64Data.length}");

        // Save message to Firestore with base64 data
        await FirebaseFirestore.instance
            .collection('chats/$_chatId/messages')
            .add({
          'type': isVideo ? 'video' : 'image',
          'mediaData': base64Data,
          'sender': widget.currentUserEmail,
          'timestamp': FieldValue.serverTimestamp(),
          'seen': false,
        });

        print("${isVideo ? 'Video' : 'Image'} sent successfully");

      }
    } catch (e) {
      print("Media upload error: $e");
      String errorMessage = "Failed to send ${isVideo ? 'video' : 'image'}";
      if (e.toString().contains("size")) {
        errorMessage = "${isVideo ? 'Video' : 'Image'} too large";
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage)),
      );
    } finally {
      setState(() => _isSendingMedia = false);
    }
  }

  // Audio message UI widget
  Widget _buildAudioMessageAlternative(Map<String, dynamic> msg, bool isMe, String msgId) {
    final isPlaying = _currentlyPlayingMsgId == msgId;

    return GestureDetector(
      onTap: () async {
        if (msg['audioData'] == null) return;

        final isPlayingThis = _currentlyPlayingMsgId == msgId;

        if (isPlayingThis) {
          await _player.stop();
          setState(() => _currentlyPlayingMsgId = null);
        } else {
          // If another audio is playing, stop it first
          if (_currentlyPlayingMsgId != null) {
            await _player.stop();
          }

          _activeAudioMsgId = msgId;
          setState(() => _currentlyPlayingMsgId = msgId);

          await _playVoiceMessageAlternative(msg['audioData'], msgId);
        }
      },

      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPlaying ? Icons.pause : Icons.play_arrow,
            color: isMe ? Colors.white : Colors.black87,
          ),
          const SizedBox(width: 8),
          Text(
            'Voice Message',
            style: TextStyle(color: isMe ? Colors.white : Colors.black87),
          ),
        ],
      ),
    );
  }

  // Image display widget
  Widget _buildImageFromBase64(String base64Data) {
    try {
      final bytes = base64Decode(base64Data);
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image),
        ),
      );
    } catch (e) {
      return const Icon(Icons.broken_image);
    }
  }

  // Video display widget (simplified - shows first frame only)
  Widget _buildVideoFromBase64(String base64Data) {
    return Container(
      height: 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.black12,
      ),
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.play_circle_filled, size: 50, color: Colors.black54),
            SizedBox(height: 8),
            Text("Video Message", style: TextStyle(color: Colors.black54)),
            Text("(Tap to download)", style: TextStyle(color: Colors.black38, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  void _clearChat() async {
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Clear Chat"),
        content: const Text("Are you sure you want to delete all messages?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Delete")),
        ],
      ),
    );

    if (confirmation == true) {
      final messages = await FirebaseFirestore.instance
          .collection('chats/$_chatId/messages')
          .get();

      for (var doc in messages.docs) {
        await doc.reference.delete();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Chat cleared")),
      );
    }
  }



  void _markMessagesAsSeen() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    _seenSubscription = FirebaseFirestore.instance
        .collection('chats/$_chatId/messages')
        .where('sender', isNotEqualTo: widget.currentUserEmail)
        .where('seen', isEqualTo: false)
        .snapshots()
        .listen((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        doc.reference.update({'seen': true});
      }
    });
  }


  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isNotEmpty) {
      FirebaseFirestore.instance.collection('chats/$_chatId/messages').add({
        'text': text,
        'sender': widget.currentUserEmail,
        'timestamp': FieldValue.serverTimestamp(),
        'seen': false,
        'type': 'text',
      });
      _messageController.clear();
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 300), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final dateTime = timestamp.toDate();
    return DateFormat('hh:mm a').format(dateTime);
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black54,
        foregroundColor: Colors.white,
        title: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(widget.peerUid).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return Text(widget.peerName);
            }

            final user = snapshot.data!.data() as Map<String, dynamic>;
            final isOnline = user['isOnline'] == true;
            final lastSeen = user['lastSeen'] as Timestamp?;

            String subtitleText;
            if (isOnline) {
              subtitleText = 'Online';
            } else if (lastSeen != null) {
              final dt = lastSeen.toDate();
              final formatted = DateFormat('MMM d, h:mm a').format(dt);
              subtitleText = 'Last seen: $formatted';
            } else {
              subtitleText = 'Offline';
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.peerName, style: const TextStyle(fontSize: 18)),
                Text(subtitleText, style: const TextStyle(fontSize: 13, color: Colors.white70)),
              ],
            );
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_forever),
            onPressed: _clearChat,
            tooltip: "Clear Chat",
          ),
        ],
      ),

      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chats/$_chatId/messages')
                  .orderBy('timestamp')
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                final messages = snapshot.data!.docs;

                WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                return ListView.builder(
                  controller: _scrollController,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index].data() as Map<String, dynamic>;
                    final isMe = msg['sender'] == widget.currentUserEmail;
                    final msgId = messages[index].id;

                    return Container(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.7),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isMe ? Colors.blueAccent : Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: _buildMessageContent(msg, isMe, msgId),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const Divider(height: 1),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 4,
                  offset: Offset(0, -1),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: TextField(
                      controller: _messageController,
                      decoration: const InputDecoration(
                        hintText: "Type a message...",
                        border: InputBorder.none,
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Voice recording button
                GestureDetector(
                  onTap: _toggleRecord,
                  child: CircleAvatar(
                    backgroundColor: _isRecording
                        ? Colors.red
                        : _isSendingVoice
                        ? Colors.orange
                        : Colors.green,
                    child: _isSendingVoice
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                        : Icon(
                      _isRecording ? Icons.stop : Icons.mic,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Attachment button
                GestureDetector(
                  onTap: _isSendingMedia ? null : () {
                    showModalBottomSheet(
                      context: context,
                      builder: (_) => SafeArea(
                        child: Wrap(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.photo),
                              title: const Text('Send Photo'),
                              onTap: () {
                                Navigator.pop(context);
                                _pickMedia(ImageSource.gallery, isVideo: false);
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.camera_alt),
                              title: const Text('Take Photo'),
                              onTap: () {
                                Navigator.pop(context);
                                _pickMedia(ImageSource.camera, isVideo: false);
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.videocam),
                              title: const Text('Send Video'),
                              onTap: () {
                                Navigator.pop(context);
                                _pickMedia(ImageSource.gallery, isVideo: true);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  child: CircleAvatar(
                    backgroundColor: _isSendingMedia ? Colors.orange : Colors.grey,
                    child: _isSendingMedia
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                        : const Icon(Icons.attach_file, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 8),
                // Send button
                CircleAvatar(
                  backgroundColor: Colors.blueAccent,
                  child: IconButton(
                    icon: const Icon(Icons.send, color: Colors.white),
                    onPressed: _sendMessage,
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildMessageContent(Map<String, dynamic> msg, bool isMe, String msgId) {
    switch (msg['type']) {
      case 'audio':
        if (msg['audioData'] != null) {
          return _buildAudioMessageAlternative(msg, isMe, msgId);
        }
        return Text('Invalid audio message',
            style: TextStyle(color: isMe ? Colors.white70 : Colors.black54));

      case 'image':
        if (msg['mediaData'] != null) {
          return _buildImageFromBase64(msg['mediaData']);
        } else if (msg['url'] != null) {
          // Fallback for old Firebase Storage images
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              msg['url'],
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return const Center(child: CircularProgressIndicator());
              },
              errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image),
            ),
          );
        }
        return Text('Invalid image message',
            style: TextStyle(color: isMe ? Colors.white70 : Colors.black54));

      case 'video':
        if (msg['mediaData'] != null) {
          return GestureDetector(
            onTap: () async {
              // Save video to temp file and open with system player
              try {
                final bytes = base64Decode(msg['mediaData']);
                final tempDir = await getTemporaryDirectory();
                final tempFile = File('${tempDir.path}/video_${DateTime.now().millisecondsSinceEpoch}.mp4');
                await tempFile.writeAsBytes(bytes);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Video saved to: ${tempFile.path}")),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Failed to open video")),
                );
              }
            },
            child: _buildVideoFromBase64(msg['mediaData']),
          );
        }
        return Text('Invalid video message',
            style: TextStyle(color: isMe ? Colors.white70 : Colors.black54));

      default:
      // Text message
        return Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if ((msg['text'] as String?)?.isNotEmpty ?? false)
              Text(
                msg['text']!,
                style: TextStyle(
                  color: isMe ? Colors.white : Colors.black87,
                  fontSize: 16,
                ),
              ),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatTimestamp(msg['timestamp']),
                  style: TextStyle(
                    color: isMe ? Colors.white70 : Colors.black45,
                    fontSize: 11,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    msg['seen'] == true ? Icons.done_all : Icons.done,
                    color: msg['seen'] == true ? Colors.blue.shade300 : Colors.white70,
                    size: 16,
                  ),
                ],
              ],
            ),
          ],
        );
    }
  }
}

class LifecycleEventHandler extends WidgetsBindingObserver {
  final AsyncCallback resumeCallBack;
  final AsyncCallback detachedCallBack;

  LifecycleEventHandler({required this.resumeCallBack, required this.detachedCallBack});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        resumeCallBack();
        break;
      case AppLifecycleState.detached:
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        detachedCallBack();
        break;
      default:
        break;
    }
  }
}
