import '../entities/post.dart';
import '../repositories/post_repository.dart';

class WatchPosts {
  const WatchPosts(this._repository);

  final PostRepository _repository;

  Stream<List<Post>> call() => _repository.watchPosts();
}
