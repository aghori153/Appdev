import 'package:flutter/material.dart';

import '../../domain/entities/post.dart';

extension CategoryIcon on PostCategory {
  IconData get icon {
    switch (this) {
      case PostCategory.idCard:
        return Icons.badge_outlined;
      case PostCategory.waterBottle:
        return Icons.water_drop_outlined;
      case PostCategory.charger:
        return Icons.power_outlined;
      case PostCategory.umbrella:
        return Icons.beach_access_outlined;
      case PostCategory.electronics:
        return Icons.devices_other_outlined;
      case PostCategory.books:
        return Icons.menu_book_outlined;
      case PostCategory.keys:
        return Icons.key_outlined;
      case PostCategory.other:
        return Icons.category_outlined;
    }
  }
}
