import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/post.dart';
import '../../domain/failures/post_failure.dart';
import '../../domain/repositories/post_repository.dart';
import '../models/post_model.dart';

class FirestorePostRepository implements PostRepository {
  FirestorePostRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _posts =>
      _firestore.collection('posts');

  @override
  Stream<List<Post>> watchPosts() {
    return _posts
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(PostModel.fromFirestore).toList())
        .handleError((Object error) {
      if (error is FirebaseException) {
        throw PostFailure(_messageFor(error.code));
      }
      throw const PostFailure('Could not load posts.');
    });
  }

  @override
  Future<void> createPost({
    required String title,
    required String description,
    required PostCategory category,
    required PostType type,
    required String location,
    required String ownerId,
    required String ownerEmail,
  }) async {
    try {
      await _posts.add(
        PostModel.newPostData(
          title: title,
          description: description,
          category: category,
          type: type,
          location: location,
          ownerId: ownerId,
          ownerEmail: ownerEmail,
        ),
      );
    } on FirebaseException catch (e) {
      throw PostFailure(_messageFor(e.code));
    }
  }

  @override
  Future<void> claimPost({
    required String postId,
    required String userId,
  }) async {
    final postRef = _posts.doc(postId);

    try {
      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(postRef);

        if (!snapshot.exists) {
          throw const PostFailure('This post no longer exists.');
        }
        if (snapshot.data()?['status'] == PostStatus.claimed.name) {
          throw const AlreadyClaimedFailure();
        }

        transaction.update(postRef, {
          'status': PostStatus.claimed.name,
          'claimedBy': userId,
          'claimedAt': FieldValue.serverTimestamp(),
        });
      });
    } on PostFailure {
      rethrow;
    } on FirebaseException catch (e) {
      throw PostFailure(_messageFor(e.code));
    }
  }

  String _messageFor(String code) {
    switch (code) {
      case 'permission-denied':
        return 'You do not have permission to do that.';
      case 'unavailable':
        return 'You appear to be offline. Try again shortly.';
      case 'not-found':
        return 'This post no longer exists.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }
}
