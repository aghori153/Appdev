import '../entities/post.dart';

class FilterPosts {
  const FilterPosts();

  List<Post> call(
    List<Post> posts, {
    PostStatus? status,
    PostCategory? category,
    String query = '',
  }) {
    final search = query.trim().toLowerCase();

    return posts.where((post) {
      if (status != null && post.status != status) return false;
      if (category != null && post.category != category) return false;
      if (search.isEmpty) return true;
      return post.title.toLowerCase().contains(search) ||
          post.description.toLowerCase().contains(search) ||
          post.location.toLowerCase().contains(search);
    }).toList();
  }
}
