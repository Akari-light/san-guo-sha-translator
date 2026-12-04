import 'dart:async';

import '../../domain/contracts/game_session_repository.dart';
import '../../domain/models/game_session_connection_state.dart';
import '../../domain/models/game_session_room.dart';
import '../../domain/models/pending_session_selection.dart';
import 'online_room_repository.dart';

class RoomModeRepository implements GameSessionRepository, GameSessionModeControl {
  RoomModeRepository({required OnlineRoomRepository? online, required GameSessionRepository? local})
      : _online = online, _local = local, _mode = online == null ? GameSessionMode.sameWifi : GameSessionMode.online {
    for (final repository in [_local, _online].whereType<GameSessionRepository>()) {
      repository.watchConnection().listen((state) {
        if (identical(_active, repository)) _changes.add(state);
      });
    }
  }

  final OnlineRoomRepository? _online;
  final GameSessionRepository? _local;
  GameSessionMode _mode;
  final _changes = StreamController<GameSessionConnectionState>.broadcast();

  GameSessionRepository get _active => _mode == GameSessionMode.online ? _online! : _local!;

  @override
  GameSessionMode get mode => _mode;

  @override
  List<GameSessionMode> get modes => [
    if (_online != null) GameSessionMode.online,
    if (_local != null) GameSessionMode.sameWifi,
  ];

  @override
  Future<void> selectMode(GameSessionMode value) async {
    if (_mode == value || !modes.contains(value)) return;
    if (currentConnection.isActive || currentConnection.status == GameSessionConnectionStatus.connecting) {
      throw StateError('Leave the current room before switching modes.');
    }
    await _active.suspend();
    _mode = value;
    _changes.add(currentConnection);
    await _active.resume();
  }

  @override
  GameSessionRoom? get currentRoom => _active.currentRoom;
  @override
  GameSessionConnectionState get currentConnection => _active.currentConnection;
  @override
  bool get hasActiveSession => _active.hasActiveSession;
  @override
  Stream<GameSessionConnectionState> watchConnection() => _changes.stream;
  @override
  Stream<GameSessionRoom?> watchRoom() => _changes.stream.map((state) => state.room);

  @override
  Future<GameSessionRoom> createRoom({required String displayName, PendingSessionSelection? pendingSelection}) =>
      _active.createRoom(displayName: displayName, pendingSelection: pendingSelection);

  @override
  Future<GameSessionRoom> joinFromInvite({required String invitePayload, required String displayName, PendingSessionSelection? pendingSelection}) async {
    final input = invitePayload.trim();
    final isLink = Uri.tryParse(input)?.hasAuthority ?? false;
    final target = isLink ? GameSessionMode.online : GameSessionMode.sameWifi;
    if (!modes.contains(target)) {
      throw StateError(isLink ? 'Online rooms are unavailable in this build.' : 'Use an online invite link to join in the browser.');
    }
    if (isLink && _online!.readInvite(input) == null) {
      throw StateError('Open the invite from the SHA website that created it.');
    }
    await selectMode(target);
    return _active.joinFromInvite(invitePayload: input, displayName: displayName, pendingSelection: pendingSelection);
  }

  @override
  Future<void> setMyGeneral({required String generalId, String? skinId}) =>
      _active.setMyGeneral(generalId: generalId, skinId: skinId);
  @override
  Future<void> clearMyGeneral() => _active.clearMyGeneral();
  @override
  Future<void> leaveRoom() => _active.leaveRoom();
  @override
  Future<void> suspend() => _active.suspend();
  @override
  Future<void> resume() => _active.resume();
}
