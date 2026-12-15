import 'package:socket_io_client/socket_io_client.dart' as io;
import 'api_service.dart';

class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  io.Socket? _socket;
  String? _token;
  final Set<String> _joinedRooms = <String>{};
  bool get isConnected => _socket?.connected == true;
  Set<String> get joinedRooms => Set.unmodifiable(_joinedRooms);

  Map<String, dynamic>? _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is List && data.isNotEmpty && data.first is Map) {
      return Map<String, dynamic>.from(data.first as Map);
    }
    return null;
  }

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
  void Function(String event, Map<String, dynamic> data)? onDataSyncSignal;

  void connect(String token) {
    if (token.isEmpty) return;
    if (_socket != null && token == _token) return;
    final roomsToRestore = Set<String>.from(_joinedRooms);
    disconnect();
    _joinedRooms.addAll(roomsToRestore);

    final socket = io.io(
      ApiService.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': token})
          .enableReconnection()
          .enableForceNew()
          .disableAutoConnect()
          .setReconnectionDelay(1500)
          .setReconnectionDelayMax(10000)
          .setTimeout(10000)
          .build(),
    );

    socket.onConnect((_) {
      for (final room in _joinedRooms) {
        socket.emit('chat:join', {'room': room});
      }
      onConnectionChanged?.call(true);
    });

    socket.onDisconnect((_) {
      onConnectionChanged?.call(false);
    });

    socket.onConnectError((_) {
      onConnectionChanged?.call(false);
    });

    socket.on('chat:message', (data) {
      final map = _asMap(data);
      if (map != null) {
        onChatMessage?.call(map);
      }
    });

    socket.on('chat:typing', (data) {
      final map = _asMap(data);
      if (map != null) {
        onTyping?.call(map);
      }
    });

    socket.on('chat:online_count', (data) {
      final map = _asMap(data);
      if (map != null && map['count'] is num) {
        onOnlineCount?.call((map['count'] as num).toInt());
      }
    });

    socket.on('chat:deleted', (data) {
      final map = _asMap(data);
      if (map != null) {
        onChatDeleted?.call(map);
      }
    });

    socket.on('community:post_created', (data) {
      final map = _asMap(data);
      if (map != null) onCommunityPostCreated?.call(map);
    });
    socket.on('community:post_liked', (data) {
      final map = _asMap(data);
      if (map != null) onCommunityPostLiked?.call(map);
    });
    socket.on('community:post_commented', (data) {
      final map = _asMap(data);
      if (map != null) onCommunityPostCommented?.call(map);
    });
    socket.on('community:post_deleted', (data) {
      final map = _asMap(data);
      if (map != null) onCommunityPostDeleted?.call(map);
    });

    socket.on('achievement_unlocked', (data) {
      final map = _asMap(data);
      if (map != null) onAchievementUnlocked?.call(map);
    });

    socket.on('streak_updated', (data) {
      final map = _asMap(data);
      if (map != null) onStreakUpdated?.call(map);
    });

    for (final evt in [
      'workout_updated',
      'nutrition_updated',
      'meal_updated',
      'profile_updated',
      'cardio_updated',
      'plan_updated',
      'metric_updated',
      'userdata_updated',
    ]) {
      socket.on(
          evt, (data) => onDataSyncSignal?.call(evt, _asMap(data) ?? const {}));
    }

    _socket = socket;
    _token = token;
    socket.connect();
  }

  void joinRoom(String room) {
    final trimmed = room.trim();
    if (trimmed.isEmpty) return;
    _joinedRooms.add(trimmed);
    if (_socket?.connected == true) {
      _socket!.emit('chat:join', {'room': trimmed});
    }
  }

  void leaveRoom(String room) {
    final trimmed = room.trim();
    if (trimmed.isEmpty) return;
    _joinedRooms.remove(trimmed);
    if (_socket?.connected == true) {
      _socket!.emit('chat:leave', {'room': trimmed});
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
    void Function(Map<String, dynamic>? response)? onAck,
  }) {
    if (_socket?.connected != true) {
      onAck?.call(null);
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
        onAck?.call(_asMap(res));
      },
    );
  }

  void disconnect() {
    _joinedRooms.clear();
    _token = null;
    if (_socket != null) {
      _socket!.dispose();
      _socket = null;
    }
    onConnectionChanged?.call(false);
  }
}
