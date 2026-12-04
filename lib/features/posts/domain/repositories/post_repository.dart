import '../entities/post.dart';

abstract class PostRepository {
  Stream<List<Post>> watchPosts();

  Future<void> createPost({
    required String title,
    required String description,
    required PostCategory category,
    required PostType type,
    required String location,
    required String ownerId,
    required String ownerEmail,
  });

  Future<void> claimPost({required String postId, required String userId});
}
