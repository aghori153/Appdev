import 'package:flutter_bloc/flutter_bloc.dart';
import 'api_service.dart';
import 'product.dart';
import 'product_event.dart';
import 'product_state.dart';

class ProductBloc extends Bloc<ProductEvent, ProductState> {
  final ApiService api;

  ProductBloc(this.api) : super(const ProductState()) {
    on<LoadProducts>(_onLoad);
    on<FilterByCategory>(_onFilter);
    on<SearchProducts>(_onSearch);
  }
  
  Future<void> _onLoad(LoadProducts e, Emitter<ProductState> emit) async {
    emit(state.copyWith(loading: true, error: null));
    try {
      final products = await api.fetchAllProducts();
      final categories = await api.fetchCategories();
      emit(state.copyWith(
        loading: false,
        allProducts: products,
        visibleProducts: products,
        categories: categories,
      ));
    } catch (_) {
      emit(state.copyWith(loading: false, error: 'Failed to load products'));
    }
  }


  void _onFilter(FilterByCategory e, Emitter<ProductState> emit) {
    emit(state.copyWith(
      selectedCategory: e.category,
      clearCategory: e.category == null,
      visibleProducts: _applyFilters(e.category, state.query), 
    ));
  }

  void _onSearch(SearchProducts e, Emitter<ProductState> emit) {
    emit(state.copyWith(
      query: e.query,
      visibleProducts: _applyFilters(state.selectedCategory, e.query),
    ));
  }

  List<Product> _applyFilters(String? category, String query) {
    final q = query.toLowerCase();
    return state.allProducts.where((p) {
      final matchesCategory = category == null || p.category == category;
      final matchesSearch = q.isEmpty || p.title.toLowerCase().contains(q);
      return matchesCategory && matchesSearch;
    }).toList();
  }
}