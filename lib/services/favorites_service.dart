import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class FavoritesService extends ChangeNotifier {
  List<Map<String, dynamic>> _favorites = [];

  List<Map<String, dynamic>> get favorites => _favorites;

  FavoritesService() {
    loadFavorites();
  }

  Future<void> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final String? favoritesJson = prefs.getString('favorites');
    
    if (favoritesJson != null) {
      final List<dynamic> decoded = json.decode(favoritesJson);
      _favorites = decoded.map((item) => Map<String, dynamic>.from(item)).toList();
    }
    notifyListeners();
  }

  Future<void> saveFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final String favoritesJson = json.encode(_favorites);
    await prefs.setString('favorites', favoritesJson);
  }

  void addFavorite(Map<String, dynamic> product) {
    // Check if already exists
    if (!_favorites.any((item) => item['id'] == product['id'])) {
      _favorites.add(Map.from(product));
      saveFavorites();
      notifyListeners();
    }
  }

  void removeFavorite(String productId) {
    _favorites.removeWhere((item) => item['id'] == productId);
    saveFavorites();
    notifyListeners();
  }

  bool isFavorite(String productId) {
    return _favorites.any((item) => item['id'] == productId);
  }

  Set<String> getFavoriteIds() {
    return _favorites.map((item) => item['id'].toString()).toSet();
  }

  int getFavoritesCount() {
    return _favorites.length;
  }

  void clearFavorites() {
    _favorites.clear();
    saveFavorites();
    notifyListeners();
  }
}