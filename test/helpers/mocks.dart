import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/domain/repositories/auth_repository.dart';
import 'package:bidcar/features/bidding/domain/repositories/bidding_repository.dart';
import 'package:bidcar/features/inspection/domain/repositories/inspection_repository.dart';
import 'package:bidcar/features/listings/domain/repositories/listings_repository.dart';
import 'package:bidcar/features/offers/domain/repositories/offers_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockListingsRepository extends Mock implements ListingsRepository {}

class MockInspectionRepository extends Mock implements InspectionRepository {}

class MockOffersRepository extends Mock implements OffersRepository {}

class MockBiddingRepository extends Mock implements BiddingRepository {}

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
