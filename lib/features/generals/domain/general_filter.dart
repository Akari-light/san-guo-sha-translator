import 'package:sgs_sha/features/generals/data/models/general_card.dart';
import 'package:sgs_sha/core/models/skill_dto.dart';
import 'package:sgs_sha/core/models/expansion.dart';

enum GeneralSortOrder {
  none, // JSON order — no sort applied
  serialNumber, // By card ID: SHU001, SHU002...
  nameAZ, // Alphabetical A → Z
  nameZA, // Alphabetical Z → A
  genderMaleFirst, // Male → Female
  genderFemaleFirst, // Female → Male
  powerHighest, // Power Index high → low
  powerLowest; // Power Index low → high

  String get label {
    switch (this) {
      case GeneralSortOrder.none:
        return 'None (Default)';
      case GeneralSortOrder.serialNumber:
        return 'Serial Number';
      case GeneralSortOrder.nameAZ:
        return 'Name A → Z';
      case GeneralSortOrder.nameZA:
        return 'Name Z → A';
      case GeneralSortOrder.genderMaleFirst:
        return 'Gender: Male → Female';
      case GeneralSortOrder.genderFemaleFirst:
        return 'Gender: Female → Male';
      case GeneralSortOrder.powerHighest:
        return 'Power ↓ High to Low';
      case GeneralSortOrder.powerLowest:
        return 'Power ↑ Low to High';
    }
  }
}

// ── Filter State
class GeneralFilterState {
  final Set<String> factions;
  final Set<String> genders;
  final Set<Expansion> expansions;
  final bool lordOnly;
  final GeneralSortOrder sortOrder;

  const GeneralFilterState({
    this.factions = const {},
    this.genders = const {},
    this.expansions = const {},
    this.lordOnly = false,
    this.sortOrder = GeneralSortOrder.none,
  });

  bool get isActive =>
      factions.isNotEmpty ||
      genders.isNotEmpty ||
      expansions.isNotEmpty ||
      lordOnly ||
      sortOrder != GeneralSortOrder.none;

  GeneralFilterState copyWith({
    Set<String>? factions,
    Set<String>? genders,
    Set<Expansion>? expansions,
    bool? lordOnly,
    GeneralSortOrder? sortOrder,
  }) {
    return GeneralFilterState(
      factions: factions ?? this.factions,
      genders: genders ?? this.genders,
      expansions: expansions ?? this.expansions,
      lordOnly: lordOnly ?? this.lordOnly,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  /// Applies filters then sort to a list of generals.
  List<GeneralCard> apply(List<GeneralCard> all) {
    List<GeneralCard> result = all;

    if (factions.isNotEmpty) {
      result = result.where((g) => factions.contains(g.faction)).toList();
    }
    if (genders.isNotEmpty) {
      result = result.where((g) => genders.contains(g.gender)).toList();
    }
    if (expansions.isNotEmpty) {
      result = result.where((g) => expansions.contains(g.expansion)).toList();
    }
    if (lordOnly) {
      result = result
          .where((g) => g.skills.any((s) => s.skillType == SkillType.lord))
          .toList();
    }

    switch (sortOrder) {
      case GeneralSortOrder.none:
        break; // preserve JSON order
      case GeneralSortOrder.serialNumber:
        result = [...result]..sort((a, b) => a.id.compareTo(b.id));
      case GeneralSortOrder.nameAZ:
        result = [...result]..sort((a, b) => a.nameEn.compareTo(b.nameEn));
      case GeneralSortOrder.nameZA:
        result = [...result]..sort((a, b) => b.nameEn.compareTo(a.nameEn));
      case GeneralSortOrder.genderMaleFirst:
        result = [...result]
          ..sort((a, b) => _compareByGender(a, b, maleFirst: true));
      case GeneralSortOrder.genderFemaleFirst:
        result = [...result]
          ..sort((a, b) => _compareByGender(a, b, maleFirst: false));
      case GeneralSortOrder.powerHighest:
        result = [...result]
          ..sort((a, b) => b.powerIndex.compareTo(a.powerIndex));
      case GeneralSortOrder.powerLowest:
        result = [...result]
          ..sort((a, b) => a.powerIndex.compareTo(b.powerIndex));
    }

    return result;
  }

  static int _compareByGender(
    GeneralCard a,
    GeneralCard b, {
    required bool maleFirst,
  }) {
    final aRank = _genderRank(a.gender, maleFirst: maleFirst);
    final bRank = _genderRank(b.gender, maleFirst: maleFirst);
    final rankCompare = aRank.compareTo(bRank);
    if (rankCompare != 0) return rankCompare;
    return a.nameEn.compareTo(b.nameEn);
  }

  static int _genderRank(String gender, {required bool maleFirst}) {
    if (maleFirst) {
      switch (gender) {
        case 'Male':
          return 0;
        case 'Female':
          return 1;
        default:
          return 2;
      }
    }

    switch (gender) {
      case 'Female':
        return 0;
      case 'Male':
        return 1;
      default:
        return 2;
    }
  }
}
