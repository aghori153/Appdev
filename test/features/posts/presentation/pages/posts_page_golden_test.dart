import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lost_found_mock/core/theme/app_theme.dart';
import 'package:lost_found_mock/features/auth/domain/entities/app_user.dart';
import 'package:lost_found_mock/features/posts/domain/repositories/post_repository.dart';
import 'package:lost_found_mock/features/posts/domain/usecases/claim_post.dart';
import 'package:lost_found_mock/features/posts/domain/usecases/filter_posts.dart';
import 'package:lost_found_mock/features/posts/domain/usecases/watch_posts.dart';
import 'package:lost_found_mock/features/posts/presentation/cubit/posts_cubit.dart';
import 'package:lost_found_mock/features/posts/presentation/pages/posts_page.dart';
import 'package:lost_found_mock/features/posts/presentation/widgets/post_card.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/test_posts.dart';

class MockPostRepository extends Mock implements PostRepository {}

void main() {
  const user = AppUser(id: 'bob', email: 'bob@iba.edu.pk');
  late PostsCubit cubit;

  setUp(() {
    final repository = MockPostRepository();
    when(() => repository.watchPosts())
        .thenAnswer((_) => Stream.value(seededPosts));
    cubit = PostsCubit(
      watchPosts: WatchPosts(repository),
      claimPost: ClaimPost(repository),
      filterPosts: const FilterPosts(),
    );
  });

  tearDown(() => cubit.close());

  Future<void> pumpPostsView(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: BlocProvider.value(
          value: cubit..start(),
          child: const PostsView(user: user),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> withShadows(Future<void> Function() body) async {
    debugDisableShadows = false;
    try {
      await body();
    } finally {
      debugDisableShadows = true;
    }
  }

  testWidgets('posts list in loaded state shows open posts', (tester) async {
    await withShadows(() async {
      await pumpPostsView(tester);

      expect(find.byType(PostCard), findsNWidgets(3));
      await expectLater(
        find.byType(PostsView),
        matchesGoldenFile('goldens/posts_list_loaded.png'),
      );
    });
  });

  testWidgets('posts list with all statuses shows open and claimed',
      (tester) async {
    await withShadows(() async {
      await pumpPostsView(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(PostsView),
        matchesGoldenFile('goldens/posts_list_all_statuses.png'),
      );
    });
  });
}
