import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/domain/repositories/auth_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

/// Sample users for tests.
abstract final class TestUsers {
  static const buyer = AppUser(
    uid: 'buyer-1',
    email: 'ali@example.com',
    name: 'Ali Khan',
    role: UserRole.buyer,
  );

  static const seller = AppUser(
    uid: 'seller-1',
    email: 'sara@example.com',
    name: 'Sara Ahmed',
    role: UserRole.seller,
  );

  static const inspector = AppUser(
    uid: 'inspector-1',
    email: 'omar@bidcar.pk',
    name: 'Omar Inspector',
    role: UserRole.inspector,
  );
}
