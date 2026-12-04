import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/post.dart';
import '../../domain/failures/post_failure.dart';
import '../../domain/usecases/claim_post.dart';
import '../../domain/usecases/filter_posts.dart';
import '../../domain/usecases/watch_posts.dart';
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
  List<Post> _allPosts = const [];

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

  void _emitVisible() {
    final visible = _filterPostsUseCase(_allPosts, status: PostStatus.open);
    emit(visible.isEmpty ? const PostsEmpty() : PostsLoaded(visible));
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
