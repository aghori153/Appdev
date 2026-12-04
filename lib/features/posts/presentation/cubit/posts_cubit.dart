import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/post.dart';
import '../../domain/failures/post_failure.dart';
import '../../domain/usecases/claim_post.dart';
import '../../domain/usecases/filter_posts.dart';
import '../../domain/usecases/watch_posts.dart';
import 'posts_filter.dart';
import 'posts_state.dart';

class PostsCubit extends Cubit<PostsState> {
  PostsCubit({
    required WatchPosts watchPosts,
    required ClaimPost claimPost,
    required FilterPosts filterPosts,
  })  : _watchPostsUseCase = watchPosts,
        _claimPostUseCase = claimPost,
        _filterPostsUseCase = filterPosts,
        super(const PostsLoading());

  final WatchPosts _watchPostsUseCase;
  final ClaimPost _claimPostUseCase;
  final FilterPosts _filterPostsUseCase;
  StreamSubscription<List<Post>>? _subscription;
  List<Post>? _allPosts;
  PostsFilter _filter = const PostsFilter();

  PostsFilter get filter => _filter;

  void start() {
    emit(const PostsLoading());
    _subscription?.cancel();
    _subscription = _watchPostsUseCase().listen(
      (posts) {
        _allPosts = posts;
        _emitVisible();
      },
      onError: (Object error) {
        emit(PostsError(
          error is PostFailure ? error.message : 'Could not load posts.',
        ));
      },
    );
  }

  void setStatus(PostStatus? status) {
    _updateFilter(PostsFilter(
      status: status,
      category: _filter.category,
      query: _filter.query,
    ));
  }

  void setCategory(PostCategory? category) {
    _updateFilter(PostsFilter(
      status: _filter.status,
      category: category,
      query: _filter.query,
    ));
  }

  void setQuery(String query) {
    _updateFilter(PostsFilter(
      status: _filter.status,
      category: _filter.category,
      query: query,
    ));
  }

  void clearFilters() => _updateFilter(const PostsFilter());

  Future<String?> claim(Post post, String userId) async {
    try {
      await _claimPostUseCase(post: post, userId: userId);
      return null;
    } on PostFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not claim this item. Please try again.';
    }
  }

  void _updateFilter(PostsFilter filter) {
    _filter = filter;
    _emitVisible();
  }

  void _emitVisible() {
    final posts = _allPosts;
    if (posts == null) return;

    final visible = _filterPostsUseCase(
      posts,
      status: _filter.status,
      category: _filter.category,
      query: _filter.query,
    );
    emit(visible.isEmpty ? PostsEmpty(_filter) : PostsLoaded(visible, _filter));
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
