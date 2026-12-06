import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../models/library_dto.dart';

class LibraryLoader {
  // ── Setup
  static final LibraryLoader _instance = LibraryLoader._internal();
  factory LibraryLoader() => _instance;
  LibraryLoader._internal();

  // ── Cache Data
  Future<List<LibraryDTO>>? _cards;
  Map<String, LibraryDTO>? _byId;

  // ── Config
  /// To add a new library type, add its file path here
  static const List<String> _libraryFiles = [
    'assets/data/library/basic.json',
    'assets/data/library/tools.json',
    'assets/data/library/weapons.json',
    'assets/data/library/armor.json',
    'assets/data/library/treasure.json',
    'assets/data/library/mounts.json',
    'assets/data/library/divine_treasure.json',
  ];

  // ── Public API
  Future<List<LibraryDTO>> getCards() {
    if (_cards case final pending?) return pending;
    final cards = <LibraryDTO>[];
    late final Future<List<LibraryDTO>> pending;
    pending = _loadCards(cards).catchError((Object error) {
      if (identical(_cards, pending)) _cards = null;
      debugPrint('[LibraryLoader] Failed to load library files: $error');
      return cards;
    });
    return _cards = pending;
  }

  Future<List<LibraryDTO>> _loadCards(List<LibraryDTO> cards) async {
    for (final path in _libraryFiles) {
      final response = await rootBundle.loadString(path);
      final data = json.decode(response) as List<dynamic>;
      cards.addAll(data.map((json) => LibraryDTO.fromJson(json)).toList());
    }
    return cards;
  }

  Future<List<LibraryDTO>> getByCategory(String category) async {
    final all = await getCards();
    return all.where((c) => c.categoryEn == category).toList();
  }

  Future<LibraryDTO?> findById(String id) async {
    final source = getCards();
    final all = await source;
    if (!identical(source, _cards)) {
      return all.where((card) => card.id == id).firstOrNull;
    }
    final byId = _byId ??= {
      for (final card in all.reversed) card.id: card,
    };
    return byId[id];
  }

  void clearCache() {
    _cards = null;
    _byId = null;
  }
}
