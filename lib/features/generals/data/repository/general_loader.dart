import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../models/general_card.dart';
import '../../../../core/models/skill_dto.dart';

class GeneralLoader {
  // ── Setup
  static final GeneralLoader _instance = GeneralLoader._internal();
  factory GeneralLoader() => _instance;
  GeneralLoader._internal();

  // ── Cache Data
  Future<List<GeneralCard>>? _generals;
  Future<Map<String, SkillDTO>>? _skills;
  Map<String, GeneralCard>? _byId;

  // ── Config
  /// To activate a file: uncomment its entry below.
  /// File is loaded as soon as it appears in this list.
  static const List<String> _expansionFiles = [
    'assets/data/generals/limit_break.json',
    'assets/data/generals/demon.json',
    'assets/data/generals/god.json',
    'assets/data/generals/standard.json',
    'assets/data/generals/myth_returns.json',
    'assets/data/generals/heroes_soul.json',
    'assets/data/generals/art_of_war.json',
    'assets/data/generals/strategic_assault.json',
    'assets/data/generals/doudizhu.json',
    'assets/data/generals/others.json',
    'assets/data/generals/utilities.json', // Tokens, markers, identity cards, HP cards
  ];

  static const String _skillsFile = 'assets/data/skills.json';

  // ── Public API
  Future<List<GeneralCard>> getGenerals() =>
      _generals ??= getSkillMap().then(_loadAllExpansions);

  Future<Map<String, SkillDTO>> getSkillMap() {
    if (_skills case final pending?) return pending;
    late final Future<Map<String, SkillDTO>> pending;
    pending = _loadSkillMap().catchError((Object error) {
      if (identical(_skills, pending)) _skills = null;
      debugPrint('[GeneralLoader] Failed to load skills.json: $error');
      return <String, SkillDTO>{};
    });
    return _skills = pending;
  }

  Future<List<GeneralCard>> getVariants(String standardId) async {
    if (standardId.isEmpty) return [];
    final all = await getGenerals();
    return all.where((g) => g.standardId == standardId).toList();
  }

  Future<List<GeneralCard>> getByFaction(String faction) async {
    final all = await getGenerals();
    return all.where((g) => g.faction == faction).toList();
  }

  Future<GeneralCard?> findById(String id) async {
    final source = getGenerals();
    final all = await source;
    if (!identical(_generals, source)) {
      return all.where((card) => card.id == id).firstOrNull;
    }
    return (_byId ??= _indexById(all))[id];
  }

  Map<String, GeneralCard> _indexById(List<GeneralCard> cards) {
    final result = <String, GeneralCard>{};
    for (final card in cards) {
      result.putIfAbsent(card.id, () => card);
    }
    return result;
  }

  void clearCache() {
    _generals = null;
    _skills = null;
    _byId = null;
  }

  // ── Private
  Future<Map<String, SkillDTO>> _loadSkillMap() async {
    final String response = await rootBundle.loadString(_skillsFile);
    final Map<String, dynamic> data = json.decode(response);
    return data.map(
      (key, value) =>
          MapEntry(key, SkillDTO.fromJson(key, value as Map<String, dynamic>)),
    );
  }

  Future<List<GeneralCard>> _loadAllExpansions(
    Map<String, SkillDTO> skillMap,
  ) async {
    final results = await Future.wait([
      for (final path in _expansionFiles) _loadExpansion(path, skillMap),
    ]);
    return results.expand((cards) => cards).toList();
  }

  Future<List<GeneralCard>> _loadExpansion(
    String path,
    Map<String, SkillDTO> skillMap,
  ) async {
    try {
      final response = await rootBundle.loadString(path);
      final data = json.decode(response) as List<dynamic>;
      return [
        for (final card in data)
          GeneralCard.fromJson(card as Map<String, dynamic>, skillMap),
      ];
    } catch (error) {
      debugPrint('[GeneralLoader] Failed to load $path: $error');
      return [];
    }
  }
}
