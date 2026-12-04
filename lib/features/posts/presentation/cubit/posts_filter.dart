import 'package:equatable/equatable.dart';

import '../../domain/entities/post.dart';

class PostsFilter extends Equatable {
  const PostsFilter({
    this.status = PostStatus.open,
    this.category,
    this.query = '',
  });

  final PostStatus? status;
  final PostCategory? category;
  final String query;

  bool get isDefault =>
      status == PostStatus.open && category == null && query.trim().isEmpty;

  @override
  List<Object?> get props => [status, category, query];
}
