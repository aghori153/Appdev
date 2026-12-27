import 'dart:async';

import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:bidcar/features/listings/presentation/cubit/listing_detail_cubit.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_listings.dart';

void main() {
  late MockListingsRepository repository;

  setUp(() => repository = MockListingsRepository());

  group('FavouritesCubit', () {
    late StreamController<Set<String>> favourites;

    setUp(() {
      favourites = StreamController.broadcast();
      when(() => repository.watchFavouriteIds('u1'))
          .thenAnswer((_) => favourites.stream);
    });

    tearDown(() => favourites.close());

    FavouritesCubit build() => FavouritesCubit(
      watchFavouriteIds: WatchFavouriteIds(repository),
      toggleFavourite: ToggleFavourite(repository),
    );

    void stubSet(Either<Failure, Unit> result) {
      when(
        () => repository.setFavourite(
          uid: any(named: 'uid'),
          listingId: any(named: 'listingId'),
          saved: any(named: 'saved'),
        ),
      ).thenAnswer((_) async => result);
    }

    blocTest<FavouritesCubit, Set<String>>(
      'follows the member\'s saved listings',
      build: build,
      act: (cubit) async {
        cubit.start('u1');
        favourites.add({'civic'});
      },
      expect: () => [
        {'civic'},
      ],
    );

    blocTest<FavouritesCubit, Set<String>>(
      'the heart fills at once, before the server answers',
      setUp: () => stubSet(const Right(unit)),
      build: build,
      act: (cubit) async {
        cubit.start('u1');
        await cubit.toggle('civic');
      },
      expect: () => [
        {'civic'},
      ],
      verify: (_) => verify(
        () =>
            repository.setFavourite(uid: 'u1', listingId: 'civic', saved: true),
      ).called(1),
    );

    blocTest<FavouritesCubit, Set<String>>(
      'the heart changes back if saving fails',
      setUp: () => stubSet(const Left(NetworkFailure())),
      build: build,
      act: (cubit) async {
        cubit.start('u1');
        await cubit.toggle('civic');
      },
      expect: () => [
        {'civic'},
        <String>{},
      ],
    );

    blocTest<FavouritesCubit, Set<String>>(
      'logging out forgets the favourites',
      build: build,
      act: (cubit) async {
        cubit.start('u1');
        favourites.add({'civic'});
        await Future<void>.delayed(Duration.zero);
        cubit.stop();
      },
      expect: () => [
        {'civic'},
        <String>{},
      ],
    );

    test('does nothing when no one is logged in', () async {
      final cubit = build();
      await cubit.toggle('civic');
      expect(cubit.state, isEmpty);
      verifyNever(
        () => repository.setFavourite(
          uid: any(named: 'uid'),
          listingId: any(named: 'listingId'),
          saved: any(named: 'saved'),
        ),
      );
    });
  });

  group('ListingDetailCubit', () {
    late StreamController<Either<Failure, Listing?>> listing;

    setUp(() {
      listing = StreamController.broadcast();
      when(() => repository.watchListing('civic'))
          .thenAnswer((_) => listing.stream);
    });

    tearDown(() => listing.close());

    ListingDetailCubit build() =>
        ListingDetailCubit(watchListing: WatchListing(repository));

    blocTest<ListingDetailCubit, ListingDetailState>(
      'shows the listing and follows its changes',
      build: build,
      act: (cubit) async {
        cubit.watch('civic');
        listing.add(Right(testListing(id: 'civic')));
        await Future<void>.delayed(Duration.zero);
        listing.add(Right(testListing(id: 'civic', highestBid: 4600000)));
      },
      expect: () => [
        const ListingDetailLoading(),
        ListingDetailLoaded(testListing(id: 'civic')),
        ListingDetailLoaded(testListing(id: 'civic', highestBid: 4600000)),
      ],
    );

    blocTest<ListingDetailCubit, ListingDetailState>(
      'reports a removed listing as not found',
      build: build,
      act: (cubit) async {
        cubit.watch('civic');
        listing.add(const Right(null));
      },
      expect: () => [
        const ListingDetailLoading(),
        const ListingDetailNotFound(),
      ],
    );

    blocTest<ListingDetailCubit, ListingDetailState>(
      'reports failures with their message',
      build: build,
      act: (cubit) async {
        cubit.watch('civic');
        listing.add(const Left(PermissionFailure()));
      },
      expect: () => [
        const ListingDetailLoading(),
        ListingDetailFailure(const PermissionFailure().message),
      ],
    );
  });
}
