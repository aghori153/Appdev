import '../entities/post.dart';
import '../failures/post_failure.dart';
import '../repositories/post_repository.dart';

class ClaimPost {
  const ClaimPost(this._repository);

  final PostRepository _repository;

  Future<void> call({required Post post, required String userId}) {
    if (post.isClaimed) {
      throw const AlreadyClaimedFailure();
    }
    if (post.ownerId == userId) {
      throw const OwnPostClaimFailure();
    }
    return _repository.claimPost(postId: post.id, userId: userId);
  }
}
