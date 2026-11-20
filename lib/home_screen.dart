import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'favorites_screen.dart';
import 'product_bloc.dart';
import 'product_card.dart';
import 'product_event.dart';
import 'product_state.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Explorer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.favorite),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FavoritesScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ---------- 1. Search bar ----------
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search products...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (q) =>
                  context.read<ProductBloc>().add(SearchProducts(q)),
            ),
          ),

          // ---------- 2. Category chips ----------
          BlocBuilder<ProductBloc, ProductState>(
            builder: (context, state) {
              return SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: state.selectedCategory == null,
                      onSelected: (_) => context
                          .read<ProductBloc>()
                          .add(FilterByCategory(null)),
                    ),
                    ...state.categories.map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(c),
                          selected: state.selectedCategory == c,
                          onSelected: (_) => context
                              .read<ProductBloc>()
                              .add(FilterByCategory(c)),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // ---------- 3. Product grid ----------
          Expanded(
            child: BlocBuilder<ProductBloc, ProductState>(
              builder: (context, state) {
                if (state.loading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (state.error != null) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(state.error!),
                        const SizedBox(height: 8),
                        // EXTRA: retry button
                        ElevatedButton(
                          onPressed: () =>
                              context.read<ProductBloc>().add(LoadProducts()),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }
                if (state.visibleProducts.isEmpty) {
                  return const Center(child: Text('No products match'));
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.62,
                  ),
                  itemCount: state.visibleProducts.length,
                  itemBuilder: (context, i) =>
                      ProductCard(product: state.visibleProducts[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
