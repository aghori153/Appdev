import 'package:equatable/equatable.dart';

sealed class CreatePostState extends Equatable {
  const CreatePostState();

  @override
  List<Object?> get props => [];
}

class CreatePostInitial extends CreatePostState {
  const CreatePostInitial();
}

class CreatePostSubmitting extends CreatePostState {
  const CreatePostSubmitting();
}

class CreatePostSuccess extends CreatePostState {
  const CreatePostSuccess();
}

class CreatePostFailure extends CreatePostState {
  const CreatePostFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
