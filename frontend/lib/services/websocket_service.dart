import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class WebSocketService {
  WebSocketChannel? _channel;
  final int liveId;
  final Function(Map<String, dynamic>) onEventReceived;
  final Function() onDisconnected;

  WebSocketService({
    required this.liveId,
    required this.onEventReceived,
    required this.onDisconnected,
  });

  void connect() {
    final host = kIsWeb ? "localhost:8000" : "10.0.2.2:8000";
    final wsUrl = "ws://$host/lives/$liveId/ws";
    
    try {
      _channel = WebSocketChannel.connect(Uri.parse(wsUrl));
      
      _channel!.stream.listen(
        (message) {
          try {
            final Map<String, dynamic> eventData = jsonDecode(message);
            onEventReceived(eventData);
          } catch (e) {
            print("[WEBSOCKET ERROR] Failed to parse message: $e");
          }
        },
        onError: (error) {
          print("[WEBSOCKET ERROR] $error");
          onDisconnected();
        },
        onDone: () {
          print("[WEBSOCKET] Connection closed");
          onDisconnected();
        },
      );
    } catch (e) {
      print("[WEBSOCKET ERROR] Connection initiation failed: $e");
      onDisconnected();
    }
  }

  void sendChatMessage(String userName, String content) {
    if (_channel != null) {
      final payload = {
        "type": "chat",
        "user_name": userName,
        "content": content
      };
      _channel!.sink.add(jsonEncode(payload));
    }
  }

  void disconnect() {
    _channel?.sink.close();
    _channel = null;
  }
}
