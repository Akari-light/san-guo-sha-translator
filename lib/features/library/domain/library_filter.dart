import 'package:sgs_sha/features/library/data/models/library_dto.dart';

enum LibrarySortOrder {
  none,
  nameAZ,
  nameZA;

  String get label {
    switch (this) {
      case LibrarySortOrder.none:
        return 'None (Default)';
      case LibrarySortOrder.nameAZ:
        return 'Name A → Z';
      case LibrarySortOrder.nameZA:
        return 'Name Z → A';
    }
  }
}

// ── Filter State
class LibraryFilterState {
  final Set<String> categories;
  final Set<String> subcategories;
  final bool hasRangeOnly;
  final LibrarySortOrder sortOrder;

  const LibraryFilterState({
    this.categories = const {},
    this.subcategories = const {},
    this.hasRangeOnly = false,
    this.sortOrder = LibrarySortOrder.none,
  });

  bool get isActive =>
      categories.isNotEmpty ||
      subcategories.isNotEmpty ||
      hasRangeOnly ||
      sortOrder != LibrarySortOrder.none;

  LibraryFilterState copyWith({
    Set<String>? categories,
    Set<String>? subcategories,
    bool? hasRangeOnly,
    LibrarySortOrder? sortOrder,
  }) {
    return LibraryFilterState(
      categories: categories ?? this.categories,
      subcategories: subcategories ?? this.subcategories,
      hasRangeOnly: hasRangeOnly ?? this.hasRangeOnly,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  List<LibraryDTO> apply(List<LibraryDTO> all) {
    List<LibraryDTO> result = all;

    if (categories.isNotEmpty) {
      result = result.where((c) => categories.contains(c.categoryEn)).toList();
    }
    if (subcategories.isNotEmpty) {
      result = result
          .where((c) => subcategories.contains(c.subCategoryEn))
          .toList();
    }
    if (hasRangeOnly) {
      result = result.where((c) => c.range != null).toList();
    }

    switch (sortOrder) {
      case LibrarySortOrder.none:
        break;
      case LibrarySortOrder.nameAZ:
        result = [...result]..sort((a, b) => a.nameEn.compareTo(b.nameEn));
      case LibrarySortOrder.nameZA:
        result = [...result]..sort((a, b) => b.nameEn.compareTo(a.nameEn));
    }

    return result;
  }
}
