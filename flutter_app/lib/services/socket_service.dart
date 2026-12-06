import 'package:socket_io_client/socket_io_client.dart' as io;
import 'api_service.dart';

class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  io.Socket? _socket;
  bool get isConnected => _socket?.connected == true;

  void Function(bool connected)? onConnectionChanged;
  void Function(Map<String, dynamic> msg)? onChatMessage;
  void Function(Map<String, dynamic> data)? onTyping;
  void Function(int count)? onOnlineCount;
  void Function(Map<String, dynamic> data)? onChatDeleted;
  void Function(Map<String, dynamic> data)? onCommunityPostCreated;
  void Function(Map<String, dynamic> data)? onCommunityPostLiked;
  void Function(Map<String, dynamic> data)? onCommunityPostCommented;
  void Function(Map<String, dynamic> data)? onCommunityPostDeleted;
  void Function(Map<String, dynamic> data)? onAchievementUnlocked;
  void Function(Map<String, dynamic> data)? onStreakUpdated;
  void Function(String event)? onDataSyncSignal;

  void connect(String token) {
    if (token.isEmpty) return;
    if (_socket != null && _socket!.connected) return;
    disconnect();

    final socket = io.io(
      ApiService.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': token})
          .enableReconnection()
          .setReconnectionDelay(1500)
          .setReconnectionDelayMax(10000)
          .setTimeout(10000)
          .build(),
    );

    socket.onConnect((_) {
      onConnectionChanged?.call(true);
    });

    socket.onDisconnect((_) {
      onConnectionChanged?.call(false);
    });

    socket.onConnectError((_) {
      onConnectionChanged?.call(false);
    });

    socket.on('chat:message', (data) {
      if (data is Map) {
        onChatMessage?.call(Map<String, dynamic>.from(data));
      }
    });

    socket.on('chat:typing', (data) {
      if (data is Map) {
        onTyping?.call(Map<String, dynamic>.from(data));
      }
    });

    socket.on('chat:online_count', (data) {
      if (data is Map && data['count'] is num) {
        onOnlineCount?.call((data['count'] as num).toInt());
      }
    });

    socket.on('chat:deleted', (data) {
      if (data is Map) {
        onChatDeleted?.call(Map<String, dynamic>.from(data));
      }
    });

    socket.on('community:post_created', (data) {
      if (data is Map) onCommunityPostCreated?.call(Map<String, dynamic>.from(data));
    });
    socket.on('community:post_liked', (data) {
      if (data is Map) onCommunityPostLiked?.call(Map<String, dynamic>.from(data));
    });
    socket.on('community:post_commented', (data) {
      if (data is Map) onCommunityPostCommented?.call(Map<String, dynamic>.from(data));
    });
    socket.on('community:post_deleted', (data) {
      if (data is Map) onCommunityPostDeleted?.call(Map<String, dynamic>.from(data));
    });

    socket.on('achievement_unlocked', (data) {
      if (data is Map) onAchievementUnlocked?.call(Map<String, dynamic>.from(data));
    });

    socket.on('streak_updated', (data) {
      if (data is Map) onStreakUpdated?.call(Map<String, dynamic>.from(data));
    });

    for (final evt in ['workout_updated', 'nutrition_updated', 'profile_updated']) {
      socket.on(evt, (_) => onDataSyncSignal?.call(evt));
    }

    _socket = socket;
  }

  void joinRoom(String room) {
    if (_socket?.connected == true) {
      _socket!.emit('chat:join', {'room': room});
    }
  }

  void leaveRoom(String room) {
    if (_socket?.connected == true) {
      _socket!.emit('chat:leave', {'room': room});
    }
  }

  void sendTyping(String room, String userName, bool isTyping) {
    if (_socket?.connected == true) {
      _socket!.emit('chat:typing', {
        'room': room,
        'userName': userName,
        'isTyping': isTyping,
      });
    }
  }

  void sendChatMessage({
    required String room,
    required String message,
    required String senderName,
    required String clientMessageId,
    String messageType = 'text',
    Map<String, dynamic>? attachment,
    void Function(bool ok)? onAck,
  }) {
    if (_socket?.connected != true) {
      onAck?.call(false);
      return;
    }
    _socket!.emitWithAck(
      'chat:send',
      {
        'room': room,
        'message': message,
        'senderName': senderName,
        'clientMessageId': clientMessageId,
        'messageType': messageType,
        if (attachment != null) 'attachment': attachment,
      },
      ack: (res) {
        final ok = res is Map && res['success'] == true;
        onAck?.call(ok);
      },
    );
  }

  void disconnect() {
    if (_socket != null) {
      _socket!.dispose();
      _socket = null;
    }
    onConnectionChanged?.call(false);
  }
}
