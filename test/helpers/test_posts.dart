import 'package:lost_found_mock/features/posts/domain/entities/post.dart';

final openPost = Post(
  id: 'post-1',
  title: 'Blue water bottle',
  description: 'Steel bottle with a dent near the cap',
  category: PostCategory.waterBottle,
  type: PostType.found,
  location: 'Library, 2nd floor',
  ownerId: 'alice',
  ownerEmail: 'alice@iba.edu.pk',
  createdAt: DateTime(2026, 12, 4, 9, 30),
);

final claimedPost = Post(
  id: 'post-2',
  title: 'Black umbrella',
  description: 'Folding umbrella, wooden handle',
  category: PostCategory.umbrella,
  type: PostType.lost,
  location: 'Cafeteria',
  ownerId: 'alice',
  ownerEmail: 'alice@iba.edu.pk',
  createdAt: DateTime(2026, 12, 4, 8, 15),
  status: PostStatus.claimed,
  claimedBy: 'carol',
);
