import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../domain/contracts/game_session_repository.dart';
import '../../domain/models/game_session_connection_state.dart';
import '../../domain/models/game_session_room.dart';
import '../../domain/models/pending_session_selection.dart';

final _roomIdPattern = RegExp(r'^[0-9a-f]{32}$');
final _tokenPattern = RegExp(r'^[0-9a-f]{64}$');

class OnlineRoomRepository implements GameSessionRepository {
  OnlineRoomRepository(this.origin);

  final Uri origin;
  final _changes = StreamController<GameSessionConnectionState>.broadcast();
  final _random = Random.secure();
  final _http = http.Client();
  GameSessionConnectionState _connection = GameSessionConnectionState.idle;
  _Seat? _seat;
  _Seat? _pending;
  String? _playerId;
  WebSocketChannel? _socket;
  StreamSubscription<dynamic>? _socketEvents;
  Timer? _retry;
  bool _suspended = false;
  bool _restoring = false;
  int _epoch = 0;

  String get _preferencesKey => 'game_session.online_seat.${origin.origin}';

  @override
  GameSessionRoom? get currentRoom => _connection.room;
  @override
  GameSessionConnectionState get currentConnection => _connection;
  @override
  bool get hasActiveSession => currentRoom != null;
  @override
  Stream<GameSessionConnectionState> watchConnection() => _changes.stream;
  @override
  Stream<GameSessionRoom?> watchRoom() => _changes.stream.map((state) => state.room);

  String? readInvite(String input) {
    final link = Uri.tryParse(input.trim());
    if (link == null ||
        !link.hasAuthority ||
        link.scheme != origin.scheme ||
        link.origin != origin.origin ||
        link.path != '/') {
      return null;
    }
    final id = link.queryParameters['room'];
    return id != null && _roomIdPattern.hasMatch(id) ? id : null;
  }

  @override
  Future<GameSessionRoom> createRoom({
    required String displayName, PendingSessionSelection? pendingSelection,
  }) => _enter('create', null, displayName, pendingSelection);

  @override
  Future<GameSessionRoom> joinFromInvite({
    required String invitePayload, required String displayName,
    PendingSessionSelection? pendingSelection,
  }) {
    final room = readInvite(invitePayload);
    if (room == null) throw StateError('Open an invite from the configured SHA website.');
    return _enter('join', room, displayName, pendingSelection);
  }

  String _secret(int bytes) =>
      List.generate(bytes, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  Future<GameSessionRoom> _enter(String action, String? id, String name, PendingSessionSelection? selection) async {
    if (_restoring || _seat != null) throw StateError('Leave the current room before starting another.');
    if (name.trim().isEmpty || name.trim().length > 40) {
      throw StateError('Enter a display name of 1 to 40 characters.');
    }
    final previous = _pending;
    final seat = previous != null && previous.action == action && (id == null || previous.id == id)
        ? previous
        : _Seat(id ?? _secret(16), _secret(32), action);
    _pending = seat;
    final Map<String, dynamic> result;
    try {
      result = await _request(seat, action, {
        'displayName': name.trim(), 'generalId': selection?.generalId, 'skinId': selection?.skinId,
      });
    } on _RoomRequestError catch (error) {
      if (error.status == 409 && action == 'create') _pending = null;
      rethrow;
    }
    _seat = seat;
    _pending = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_preferencesKey, '${seat.id}:${seat.token}');
    _receive(result);
    unawaited(_connect());
    return currentRoom!;
  }

  Future<Map<String, dynamic>> _request(_Seat seat, String action, [Map<String, dynamic>? data]) async {
    final endpoint = origin.resolve('/api/rooms/${seat.id}/$action');
    final headers = {'Authorization': 'Bearer ${seat.token}', 'Content-Type': 'application/json'};
    final result = await (action == 'state'
        ? _http.get(endpoint, headers: headers)
        : _http.post(endpoint, headers: headers, body: jsonEncode(data ?? {})))
        .timeout(const Duration(seconds: 12));
    final Map<String, dynamic> body;
    try {
      body = jsonDecode(utf8.decode(result.bodyBytes)) as Map<String, dynamic>;
    } on FormatException {
      throw StateError('The online room service is currently unavailable.');
    } on TypeError {
      throw StateError('The online room service returned invalid data.');
    }
    if (result.statusCode >= 400) {
      throw _RoomRequestError(result.statusCode, body['error'] as String? ?? 'Room request failed.');
    }
    return body;
  }

  void _receive(Map<String, dynamic> data) {
    final decoded = data['room'] as Map<String, dynamic>;
    final incoming = GameSessionRoom.fromJson(decoded).copyWith(
      invitePayload: origin.resolve('/').replace(queryParameters: {'room': decoded['roomId'] as String}).toString(),
    );
    if (incoming.roomId == currentRoom?.roomId && incoming.revision < currentRoom!.revision) return;
    _playerId = (data['playerId'] as String?) ?? _playerId;
    final isHost = incoming.coordinatorPlayerId == _playerId;
    _update(GameSessionConnectionState(
      room: incoming,
      status: isHost ? GameSessionConnectionStatus.hosting : GameSessionConnectionStatus.connected,
      isHost: isHost,
    ));
  }

  void _update(GameSessionConnectionState connection) {
    _connection = connection;
    _changes.add(connection);
  }

  Future<void> _connect() async {
    final seat = _seat;
    if (_suspended || seat == null || _socket != null) return;
    final epoch = ++_epoch;
    try {
      final endpoint = origin.resolve('/api/rooms/${seat.id}/watch').replace(
        scheme: origin.scheme == 'https' ? 'wss' : 'ws',
      );
      final socket = WebSocketChannel.connect(endpoint);
      _socket = socket;
      _socketEvents = socket.stream.listen((event) {
        if (epoch != _epoch) return;
        try {
          _receive(jsonDecode(event as String) as Map<String, dynamic>);
        } catch (_) {
          _handleDisconnect(epoch);
        }
      }, onError: (_) => _handleDisconnect(epoch), onDone: () => _handleDisconnect(epoch));
      await socket.ready.timeout(const Duration(seconds: 10));
      if (epoch == _epoch) socket.sink.add(seat.token);
    } catch (_) {
      _handleDisconnect(epoch);
    }
  }

  void _handleDisconnect(int epoch) {
    if (epoch != _epoch || _suspended || _seat == null) return;
    _disconnect();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_seat == null || _suspended) return;
    _update(_connection.copyWith(
      status: GameSessionConnectionStatus.reconnecting,
      message: 'Reconnecting to the online room…',
    ));
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 3), () => unawaited(resume()));
  }

  void _disconnect() {
    _epoch++;
    _retry?.cancel();
    unawaited(_socketEvents?.cancel());
    final socket = _socket;
    _socketEvents = null;
    _socket = null;
    if (socket != null) {
      unawaited(socket.sink.close().then<void>((_) {}, onError: (Object _) {}));
    }
  }

  @override
  Future<void> resume() async {
    _suspended = false;
    if (_restoring || _socket != null) return;
    _restoring = true;
    try {
      if (_seat == null) {
        final prefs = await SharedPreferences.getInstance();
        final stored = prefs.getString(_preferencesKey)?.split(':');
        if (stored == null ||
            stored.length != 2 ||
            !_roomIdPattern.hasMatch(stored.first) ||
            !_tokenPattern.hasMatch(stored.last)) {
          return;
        }
        _seat = _Seat(stored.first, stored.last, 'join');
      }
      final seat = _seat!;
      final result = await _request(seat, 'state');
      if (_seat != seat || _suspended) return;
      _receive(result);
      await _connect();
    } on _RoomRequestError catch (error) {
      if (error.isClosed) {
        await _clear(error.message);
      } else {
        _scheduleReconnect();
      }
    } catch (_) {
      _scheduleReconnect();
    } finally {
      _restoring = false;
    }
  }

  @override
  Future<void> suspend() async {
    _suspended = true;
    _disconnect();
  }

  @override
  Future<void> setMyGeneral({required String generalId, String? skinId}) =>
      _select(generalId, skinId);

  @override
  Future<void> clearMyGeneral() => _select(null, null);

  Future<void> _select(String? generalId, String? skinId) async {
    final seat = _seat;
    if (seat == null) throw StateError('Join a room first.');
    try {
      final result = await _request(seat, 'selection', {'generalId': generalId, 'skinId': skinId});
      if (_seat == seat) _receive(result);
    } on _RoomRequestError catch (error) {
      if (error.isClosed && _seat == seat) await _clear(error.message);
      rethrow;
    }
  }

  @override
  Future<void> leaveRoom() async {
    final seat = _seat;
    if (seat == null) return;
    try {
      await _request(seat, 'leave');
    } on _RoomRequestError catch (error) {
      if (!error.isClosed) rethrow;
    }
    await _clear();
  }

  Future<void> _clear([String? message]) async {
    _disconnect();
    _seat = null;
    _playerId = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_preferencesKey);
    _update(GameSessionConnectionState(status: GameSessionConnectionStatus.closed, message: message));
  }
}

class _Seat {
  const _Seat(this.id, this.token, this.action);
  final String id;
  final String token;
  final String action;
}

class _RoomRequestError implements Exception {
  const _RoomRequestError(this.status, this.message);
  final int status;
  final String message;

  bool get isClosed => status == 403 || status == 404;

  @override
  String toString() => message;
}
