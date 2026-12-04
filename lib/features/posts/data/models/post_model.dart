import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/post.dart';

class PostModel extends Post {
  const PostModel({
    required super.id,
    required super.title,
    required super.description,
    required super.category,
    required super.type,
    required super.location,
    required super.ownerId,
    required super.ownerEmail,
    required super.createdAt,
    super.status,
    super.claimedBy,
  });

  factory PostModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return PostModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      category: PostCategory.values.asNameMap()[data['category']] ??
          PostCategory.other,
      type: PostType.values.asNameMap()[data['type']] ?? PostType.lost,
      location: data['location'] as String? ?? '',
      ownerId: data['ownerId'] as String? ?? '',
      ownerEmail: data['ownerEmail'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: PostStatus.values.asNameMap()[data['status']] ?? PostStatus.open,
      claimedBy: data['claimedBy'] as String?,
    );
  }

  static Map<String, dynamic> newPostData({
    required String title,
    required String description,
    required PostCategory category,
    required PostType type,
    required String location,
    required String ownerId,
    required String ownerEmail,
  }) {
    return {
      'title': title,
      'description': description,
      'category': category.name,
      'type': type.name,
      'location': location,
      'ownerId': ownerId,
      'ownerEmail': ownerEmail,
      'status': PostStatus.open.name,
      'claimedBy': null,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
