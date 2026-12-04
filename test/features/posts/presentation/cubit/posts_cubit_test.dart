import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lost_found_mock/features/posts/domain/entities/post.dart';
import 'package:lost_found_mock/features/posts/domain/failures/post_failure.dart';
import 'package:lost_found_mock/features/posts/domain/repositories/post_repository.dart';
import 'package:lost_found_mock/features/posts/domain/usecases/claim_post.dart';
import 'package:lost_found_mock/features/posts/domain/usecases/filter_posts.dart';
import 'package:lost_found_mock/features/posts/domain/usecases/watch_posts.dart';
import 'package:lost_found_mock/features/posts/presentation/cubit/posts_cubit.dart';
import 'package:lost_found_mock/features/posts/presentation/cubit/posts_filter.dart';
import 'package:lost_found_mock/features/posts/presentation/cubit/posts_state.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/test_posts.dart';

class MockPostRepository extends Mock implements PostRepository {}

void main() {
  late MockPostRepository repository;

  PostsCubit buildCubit() => PostsCubit(
        watchPosts: WatchPosts(repository),
        claimPost: ClaimPost(repository),
        filterPosts: const FilterPosts(),
      );

  setUp(() {
    repository = MockPostRepository();
  });

  group('claim', () {
    test('returns null when the claim succeeds', () async {
      when(() => repository.claimPost(postId: 'post-1', userId: 'bob'))
          .thenAnswer((_) async {});

      final error = await buildCubit().claim(openPost, 'bob');

      expect(error, isNull);
      verify(() => repository.claimPost(postId: 'post-1', userId: 'bob'))
          .called(1);
    });

    test('rejects an already-claimed post without calling Firestore',
        () async {
      final error = await buildCubit().claim(claimedPost, 'bob');

      expect(error, const AlreadyClaimedFailure().message);
      verifyNever(
        () => repository.claimPost(
          postId: any(named: 'postId'),
          userId: any(named: 'userId'),
        ),
      );
    });

    test('returns the message when someone else claims it first', () async {
      when(() => repository.claimPost(postId: 'post-1', userId: 'bob'))
          .thenAnswer((_) async => throw const AlreadyClaimedFailure());

      final error = await buildCubit().claim(openPost, 'bob');

      expect(error, const AlreadyClaimedFailure().message);
    });
  });

  group('start', () {
    blocTest<PostsCubit, PostsState>(
      'emits loading then loaded with only open posts',
      setUp: () => when(() => repository.watchPosts())
          .thenAnswer((_) => Stream.value([openPost, claimedPost])),
      build: buildCubit,
      act: (cubit) => cubit.start(),
      expect: () => [
        const PostsLoading(),
        PostsLoaded([openPost], const PostsFilter()),
      ],
    );

    blocTest<PostsCubit, PostsState>(
      'emits empty when there are no open posts',
      setUp: () => when(() => repository.watchPosts())
          .thenAnswer((_) => Stream.value([claimedPost])),
      build: buildCubit,
      act: (cubit) => cubit.start(),
      expect: () => [
        const PostsLoading(),
        const PostsEmpty(PostsFilter()),
      ],
    );

    blocTest<PostsCubit, PostsState>(
      'emits error when the stream fails',
      setUp: () => when(() => repository.watchPosts()).thenAnswer(
        (_) => Stream.error(const PostFailure('No internet connection.')),
      ),
      build: buildCubit,
      act: (cubit) => cubit.start(),
      expect: () => [
        const PostsLoading(),
        const PostsError('No internet connection.'),
      ],
    );

    blocTest<PostsCubit, PostsState>(
      'shows claimed posts when the status filter is changed',
      setUp: () => when(() => repository.watchPosts())
          .thenAnswer((_) => Stream.value([openPost, claimedPost])),
      build: buildCubit,
      act: (cubit) async {
        cubit.start();
        await Future<void>.delayed(Duration.zero);
        cubit.setStatus(PostStatus.claimed);
      },
      skip: 2,
      expect: () => [
        PostsLoaded(
          [claimedPost],
          const PostsFilter(status: PostStatus.claimed),
        ),
      ],
    );
  });
}
