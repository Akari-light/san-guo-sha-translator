import '../../domain/contracts/game_session_repository.dart';
import 'local_room_game_session_repository.dart';

GameSessionRepository? get nativeRoomRepository =>
    LocalRoomGameSessionRepository.instance;
