import '../entities/post.dart';
import '../failures/post_failure.dart';
import '../repositories/post_repository.dart';

class CreatePost {
  const CreatePost(this._repository);

  final PostRepository _repository;

  Future<void> call({
    required String title,
    required String description,
    required PostCategory category,
    required PostType type,
    required String location,
    required String ownerId,
    required String ownerEmail,
  }) {
    if (title.trim().isEmpty || location.trim().isEmpty) {
      throw const PostFailure('Title and location are required.');
    }
    return _repository.createPost(
      title: title.trim(),
      description: description.trim(),
      category: category,
      type: type,
      location: location.trim(),
      ownerId: ownerId,
      ownerEmail: ownerEmail,
    );
  }
}
