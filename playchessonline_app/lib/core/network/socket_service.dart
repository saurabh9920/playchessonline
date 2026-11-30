import 'package:socket_io_client/socket_io_client.dart' as io;

class SocketService {
  SocketService({String? serverUrl})
      : serverUrl = serverUrl ??
            const String.fromEnvironment(
              'API_BASE_URL',
              defaultValue: 'https://playchessonline-server.onrender.com',
            );

  final String serverUrl;
  io.Socket? _socket;

  bool get isConnected => _socket?.connected ?? false;

  void connect({String? token, String? username}) {
    disconnect();
    _socket = io.io(
      serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .setAuth({
            if (token != null) 'token': token,
            if (username != null) 'username': username,
          })
          .build(),
    );
    _socket!.connect();
  }

  void on(String event, void Function(dynamic data) handler) {
    _socket?.on(event, handler);
  }

  void off(String event) {
    _socket?.off(event);
  }

  void emit(String event, [dynamic data]) {
    _socket?.emit(event, data);
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }
}

