import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/post.dart';
import '../cubit/posts_cubit.dart';
import '../cubit/posts_state.dart';
import 'category_icon.dart';

class FilterBar extends StatefulWidget {
  const FilterBar({super.key});

  @override
  State<FilterBar> createState() => _FilterBarState();
}

class _FilterBarState extends State<FilterBar> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: context.read<PostsCubit>().filter.query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    context.read<PostsCubit>().setQuery('');
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PostsCubit, PostsState>(
      listener: (context, state) {
        final query = context.read<PostsCubit>().filter.query;
        if (query.isEmpty && _searchController.text.isNotEmpty) {
          _searchController.clear();
        }
      },
      builder: (context, state) {
        final cubit = context.read<PostsCubit>();
        final filter = cubit.filter;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: TextField(
                controller: _searchController,
                onChanged: cubit.setQuery,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search title, description or location',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: filter.query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: _clearSearch,
                        ),
                ),
              ),
            ),
            _ChipRow(
              children: [
                _chip(
                  label: 'Open',
                  selected: filter.status == PostStatus.open,
                  onTap: () => cubit.setStatus(PostStatus.open),
                ),
                _chip(
                  label: 'Claimed',
                  selected: filter.status == PostStatus.claimed,
                  onTap: () => cubit.setStatus(PostStatus.claimed),
                ),
                _chip(
                  label: 'All',
                  selected: filter.status == null,
                  onTap: () => cubit.setStatus(null),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            _ChipRow(
              children: [
                _chip(
                  label: 'All categories',
                  selected: filter.category == null,
                  onTap: () => cubit.setCategory(null),
                ),
                for (final category in PostCategory.values)
                  _chip(
                    label: category.label,
                    icon: category.icon,
                    selected: filter.category == category,
                    onTap: () => cubit.setCategory(
                      filter.category == category ? null : category,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return ChoiceChip(
      label: Text(label),
      avatar: icon == null ? null : Icon(icon, size: 18),
      showCheckmark: false,
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (_, index) => children[index],
      ),
    );
  }
}
