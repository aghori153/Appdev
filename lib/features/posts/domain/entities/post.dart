import 'package:equatable/equatable.dart';

enum PostType {
  lost('Lost'),
  found('Found');

  const PostType(this.label);

  final String label;
}

enum PostCategory {
  idCard('ID card'),
  waterBottle('Water bottle'),
  charger('Charger'),
  umbrella('Umbrella'),
  electronics('Electronics'),
  books('Books'),
  keys('Keys'),
  other('Other');

  const PostCategory(this.label);

  final String label;
}

enum PostStatus {
  open('Open'),
  claimed('Claimed');

  const PostStatus(this.label);

  final String label;
}

class Post extends Equatable {
  const Post({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.type,
    required this.location,
    required this.ownerId,
    required this.ownerEmail,
    required this.createdAt,
    this.status = PostStatus.open,
    this.claimedBy,
  });

  final String id;
  final String title;
  final String description;
  final PostCategory category;
  final PostType type;
  final String location;
  final String ownerId;
  final String ownerEmail;
  final DateTime createdAt;
  final PostStatus status;
  final String? claimedBy;

  bool get isClaimed => status == PostStatus.claimed;

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        category,
        type,
        location,
        ownerId,
        ownerEmail,
        createdAt,
        status,
        claimedBy,
      ];
}
