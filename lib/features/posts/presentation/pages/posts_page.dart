import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/post.dart';
import '../../domain/repositories/post_repository.dart';
import '../../domain/usecases/claim_post.dart';
import '../../domain/usecases/filter_posts.dart';
import '../../domain/usecases/watch_posts.dart';
import '../cubit/posts_cubit.dart';
import '../cubit/posts_state.dart';
import 'create_post_page.dart';
import '../widgets/filter_bar.dart';
import '../widgets/post_card.dart';
import '../widgets/status_message.dart';

class PostsPage extends StatelessWidget {
  const PostsPage({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<PostRepository>();

    return BlocProvider(
      create: (_) => PostsCubit(
        watchPosts: WatchPosts(repository),
        claimPost: ClaimPost(repository),
        filterPosts: const FilterPosts(),
      )..start(),
      child: PostsView(user: user),
    );
  }
}

class PostsView extends StatelessWidget {
  const PostsView({super.key, required this.user});

  final AppUser user;

  Future<void> _claim(BuildContext context, Post post) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await context.read<PostsCubit>().claim(post, user.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(error ?? 'You claimed "${post.title}".')),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lost & Found'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthCubit>().signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => CreatePostPage(user: user)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Post item'),
      ),
      body: Column(
        children: [
          const FilterBar(),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: BlocBuilder<PostsCubit, PostsState>(
              builder: (context, state) {
                return switch (state) {
                  PostsLoading() =>
                    const Center(child: CircularProgressIndicator()),
                  PostsEmpty(:final filter) => filter.isDefault
                      ? const StatusMessage(
                          icon: Icons.inventory_2_outlined,
                          title: 'No open posts',
                          message: 'Lost or found something on campus? '
                              'Tap Post item so others can see.',
                        )
                      : StatusMessage(
                          icon: Icons.search_off,
                          title: 'No matching posts',
                          message: 'Try a different search or filter.',
                          actionLabel: 'Clear filters',
                          onAction: () =>
                              context.read<PostsCubit>().clearFilters(),
                        ),
                  PostsError(:final message) => StatusMessage(
                      icon: Icons.cloud_off_outlined,
                      title: 'Could not load posts',
                      message: message,
                      actionLabel: 'Try again',
                      onAction: () => context.read<PostsCubit>().start(),
                    ),
                  PostsLoaded(:final posts) => ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        96,
                      ),
                      itemCount: posts.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, index) {
                        final post = posts[index];
                        return PostCard(
                          post: post,
                          currentUserId: user.id,
                          onClaim: () => _claim(context, post),
                        );
                      },
                    ),
                };
              },
            ),
          ),
        ],
      ),
    );
  }
}
