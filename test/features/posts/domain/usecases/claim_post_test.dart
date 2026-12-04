import 'package:flutter_test/flutter_test.dart';
import 'package:lost_found_mock/features/posts/domain/failures/post_failure.dart';
import 'package:lost_found_mock/features/posts/domain/repositories/post_repository.dart';
import 'package:lost_found_mock/features/posts/domain/usecases/claim_post.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/test_posts.dart';

class MockPostRepository extends Mock implements PostRepository {}

void main() {
  late MockPostRepository repository;
  late ClaimPost claimPost;

  setUp(() {
    repository = MockPostRepository();
    claimPost = ClaimPost(repository);
  });

  test('claims an open post through the repository', () async {
    when(() => repository.claimPost(postId: 'post-1', userId: 'bob'))
        .thenAnswer((_) async {});

    await claimPost(post: openPost, userId: 'bob');

    verify(() => repository.claimPost(postId: 'post-1', userId: 'bob'))
        .called(1);
  });

  test('rejects a post that is already claimed', () async {
    expect(
      () => claimPost(post: claimedPost, userId: 'bob'),
      throwsA(isA<AlreadyClaimedFailure>()),
    );

    verifyNever(
      () => repository.claimPost(
        postId: any(named: 'postId'),
        userId: any(named: 'userId'),
      ),
    );
  });

  test('rejects claiming your own post', () async {
    expect(
      () => claimPost(post: openPost, userId: 'alice'),
      throwsA(isA<OwnPostClaimFailure>()),
    );

    verifyNever(
      () => repository.claimPost(
        postId: any(named: 'postId'),
        userId: any(named: 'userId'),
      ),
    );
  });

  test('rejects when another student claimed it first', () async {
    when(() => repository.claimPost(postId: 'post-1', userId: 'bob'))
        .thenAnswer((_) async => throw const AlreadyClaimedFailure());

    await expectLater(
      claimPost(post: openPost, userId: 'bob'),
      throwsA(isA<AlreadyClaimedFailure>()),
    );
  });
}
