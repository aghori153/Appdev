import 'package:equatable/equatable.dart';

import '../../domain/entities/post.dart';
import 'posts_filter.dart';

sealed class PostsState extends Equatable {
  const PostsState();

  @override
  List<Object?> get props => [];
}

class PostsLoading extends PostsState {
  const PostsLoading();
}

class PostsLoaded extends PostsState {
  const PostsLoaded(this.posts, this.filter);

  final List<Post> posts;
  final PostsFilter filter;

  @override
  List<Object?> get props => [posts, filter];
}

class PostsEmpty extends PostsState {
  const PostsEmpty(this.filter);

  final PostsFilter filter;

  @override
  List<Object?> get props => [filter];
}

class PostsError extends PostsState {
  const PostsError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
