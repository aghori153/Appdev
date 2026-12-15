import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/domain/repositories/auth_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

/// Sample users for tests.
abstract final class TestUsers {
  static const member = AppUser(
    uid: 'member-1',
    email: 'ali@example.com',
    name: 'Ali Khan',
    role: UserRole.user,
  );

  static const otherMember = AppUser(
    uid: 'member-2',
    email: 'sara@example.com',
    name: 'Sara Ahmed',
    role: UserRole.user,
  );

  static const inspector = AppUser(
    uid: 'inspector-1',
    email: 'omar@bidcar.pk',
    name: 'Omar Inspector',
    role: UserRole.inspector,
  );
}
