import '../entities/room.dart';

abstract class RoomRepository {
  Stream<List<Room>> watchRooms();
}
