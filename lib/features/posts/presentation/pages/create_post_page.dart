import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../domain/entities/post.dart';
import '../../domain/repositories/post_repository.dart';
import '../../domain/usecases/create_post.dart';
import '../cubit/create_post_cubit.dart';
import '../cubit/create_post_state.dart';
import '../widgets/category_icon.dart';

class CreatePostPage extends StatelessWidget {
  const CreatePostPage({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => CreatePostCubit(
        createPost: CreatePost(context.read<PostRepository>()),
      ),
      child: _CreatePostForm(user: user),
    );
  }
}

class _CreatePostForm extends StatefulWidget {
  const _CreatePostForm({required this.user});

  final AppUser user;

  @override
  State<_CreatePostForm> createState() => _CreatePostFormState();
}

class _CreatePostFormState extends State<_CreatePostForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  PostType _type = PostType.lost;
  PostCategory _category = PostCategory.idCard;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<CreatePostCubit>().submit(
          title: _titleController.text,
          description: _descriptionController.text,
          category: _category,
          type: _type,
          location: _locationController.text,
          ownerId: widget.user.id,
          ownerEmail: widget.user.email,
        );
  }

  String? _required(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocConsumer<CreatePostCubit, CreatePostState>(
      listener: (context, state) {
        if (state is CreatePostSuccess) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Your post is live.')));
          Navigator.of(context).pop();
        } else if (state is CreatePostFailure) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      builder: (context, state) {
        final isSubmitting = state is CreatePostSubmitting;

        return Scaffold(
          appBar: AppBar(title: const Text('New post')),
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Text('What happened?', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.sm),
                  SegmentedButton<PostType>(
                    segments: const [
                      ButtonSegment(
                        value: PostType.lost,
                        label: Text('I lost something'),
                        icon: Icon(Icons.search),
                      ),
                      ButtonSegment(
                        value: PostType.found,
                        label: Text('I found something'),
                        icon: Icon(Icons.volunteer_activism_outlined),
                      ),
                    ],
                    selected: {_type},
                    onSelectionChanged: (selection) =>
                        setState(() => _type = selection.first),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  DropdownButtonFormField<PostCategory>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final category in PostCategory.values)
                        DropdownMenuItem(
                          value: category,
                          child: Row(
                            children: [
                              Icon(category.icon, size: 20),
                              const SizedBox(width: AppSpacing.sm),
                              Text(category.label),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _category = value);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Title',
                      hintText: 'e.g. Black Anker charger',
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _descriptionController,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Colour, brand, anything that identifies it',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _locationController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Location',
                      hintText: 'e.g. Library, 2nd floor',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FilledButton(
                    onPressed: isSubmitting ? null : _submit,
                    child: isSubmitting
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Text('Post item'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
