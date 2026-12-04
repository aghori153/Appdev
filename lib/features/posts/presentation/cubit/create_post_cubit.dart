import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/post.dart';
import '../../domain/failures/post_failure.dart';
import '../../domain/usecases/create_post.dart';
import 'create_post_state.dart';

class CreatePostCubit extends Cubit<CreatePostState> {
  CreatePostCubit({required CreatePost createPost})
      : _createPostUseCase = createPost,
        super(const CreatePostInitial());

  final CreatePost _createPostUseCase;

  Future<void> submit({
    required String title,
    required String description,
    required PostCategory category,
    required PostType type,
    required String location,
    required String ownerId,
    required String ownerEmail,
  }) async {
    emit(const CreatePostSubmitting());
    try {
      await _createPostUseCase(
        title: title,
        description: description,
        category: category,
        type: type,
        location: location,
        ownerId: ownerId,
        ownerEmail: ownerEmail,
      );
      emit(const CreatePostSuccess());
    } on PostFailure catch (e) {
      emit(CreatePostFailure(e.message));
    } catch (_) {
      emit(const CreatePostFailure('Could not post this item. Try again.'));
    }
  }
}
