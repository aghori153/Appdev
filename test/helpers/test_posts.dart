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
  createdAt: DateTime(2026, 12, 4, 10, 0),
  status: PostStatus.claimed,
  claimedBy: 'carol',
);

final ownPost = Post(
  id: 'post-3',
  title: 'IBA student ID card',
  description: 'Blue lanyard, ERP starts with 29',
  category: PostCategory.idCard,
  type: PostType.lost,
  location: 'Main gate',
  ownerId: 'bob',
  ownerEmail: 'bob@iba.edu.pk',
  createdAt: DateTime(2026, 12, 4, 10, 5),
);

final chargerPost = Post(
  id: 'post-4',
  title: 'Anker USB-C charger',
  description: 'White 20W brick, no cable',
  category: PostCategory.charger,
  type: PostType.found,
  location: 'Tabba Academic Block, Room 12',
  ownerId: 'carol',
  ownerEmail: 'carol@iba.edu.pk',
  createdAt: DateTime(2026, 12, 4, 9, 50),
);

final seededPosts = [ownPost, claimedPost, chargerPost, openPost];
