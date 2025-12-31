
import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:intl/intl.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late IO.Socket socket;
  String? username;
  bool isConnected = false;
  bool isTyping = false;
  String typingUser = '';

  final List<Map<String, dynamic>> messages = [];

  @override
  void initState() {
    super.initState();
    _initSocket();
  }

  void _initSocket() {
    // Change this URL to your deployed server URL in production
    const url = 'http://192.168.42.161:3000'; // or 'https://your-server.onrender.com'

    socket = IO.io(
      url,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );

    socket.connect();

    // Connection events
    socket.onConnect((_) {
      setState(() => isConnected = true);
    });

    socket.onDisconnect((_) {
      setState(() => isConnected = false);
    });

    // Listen for events
    socket.on('joined', (data) {
      setState(() {
        username = data['username'];
        messages.add({
          'type': 'system',
          'text': data['welcome'],
          'timestamp': DateTime.now().toIso8601String(),
        });
      });
      _scrollToBottom();
    });

    socket.on('userJoined', (data) {
      _addSystemMessage(data['message']);
    });

    socket.on('userLeft', (data) {
      _addSystemMessage(data['message']);
    });

    socket.on('message', (msg) {
      setState(() {
        messages.add({
          'type': 'message',
          'username': msg['username'],
          'text': msg['text'],
          'timestamp': msg['timestamp'],
          'isMe': msg['username'] == username,
        });
      });
      _scrollToBottom();
    });

    socket.on('history', (history) {
      setState(() {
        messages.addAll(history.map((m) => {
              'type': 'message',
              'username': m['username'],
              'text': m['text'],
              'timestamp': m['timestamp'],
              'isMe': m['username'] == username,
            }));
      });
      _scrollToBottom();
    });

    socket.on('typing', (data) {
      setState(() {
        typingUser = data['username'];
        isTyping = true;
      });
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted && typingUser == data['username']) {
          setState(() => isTyping = false);
        }
      });
    });
  }

  void _joinChat() {
    final name = _usernameController.text.trim();
    if (name.isEmpty) return;

    socket.emit('join', name);
    _usernameController.clear();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty || !isConnected) return;

    socket.emit('message', text);
    _messageController.clear();

    // Stop typing indicator
    socket.emit('stopTyping');
  }

  void _onTyping() {
    if (!isConnected) return;
    socket.emit('typing');
  }

  void _addSystemMessage(String text) {
    setState(() {
      messages.add({
        'type': 'system',
        'text': text,
        'timestamp': DateTime.now().toIso8601String(),
      });
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    socket.disconnect();
    _messageController.dispose();
    _usernameController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (username == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Join Chat')),
        body: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextField(
                controller: _usernameController,
                decoration: const InputDecoration(
                  labelText: 'Your nickname',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
                autofocus: true,
                onSubmitted: (_) => _joinChat(),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _joinChat,
                child: const Text('Join Chat'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Real Time Message'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Text(
              isConnected ? 'Online' : 'Offline',
              style: TextStyle(
                color: isConnected ? Colors.green[300] : Colors.red[300],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: messages.length + (isTyping ? 1 : 0),
              itemBuilder: (context, index) {
                if (index < messages.length) {
                  final msg = messages[index];
                  if (msg['type'] == 'system') {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          msg['text'],
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontStyle: FontStyle.italic,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  }

                  final isMe = msg['isMe'] == true;
                  return Align(
                    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isMe ? Colors.deepPurple[700] : Colors.grey[850],
                        borderRadius: BorderRadius.circular(18),
                      ),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.75,
                      ),
                      child: Column(
                        crossAxisAlignment:
                            isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        children: [
                          Text(
                            msg['username'],
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[400],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(msg['text']),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('HH:mm').format(DateTime.parse(msg['timestamp'])),
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                // Typing indicator
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: Text(
                    '$typingUser is typing...',
                    style: TextStyle(
                      color: Colors.grey[500],
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                );
              },
            ),
          ),

          // Input area
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: Colors.grey[900],
              border: Border(
                top: BorderSide(color: Colors.grey[800]!),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.grey[800],
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    onChanged: (value) {
                      if (value.isNotEmpty) {
                        _onTyping();
                      }
                    },
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.deepPurpleAccent),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
