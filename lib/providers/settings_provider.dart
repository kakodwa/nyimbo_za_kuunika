import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/analytics_service.dart';

class SettingsProvider extends ChangeNotifier {
  double _fontSize = 18.0;
  List<int> _favoriteHymnNumbers = [];
  String? _authToken;
  String? _displayName;
  bool _isSubscribed = false;

  double get fontSize => _fontSize;
  List<int> get favoriteHymnNumbers => _favoriteHymnNumbers;
  String? get authToken => _authToken;
  String? get displayName => _displayName;
  bool get isLoggedIn => _authToken != null && _authToken!.isNotEmpty;
  bool get isSubscribed => _isSubscribed;

  SettingsProvider() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _fontSize = prefs.getDouble('font_size') ?? 18.0;
    _favoriteHymnNumbers = prefs.getStringList('favorites')?.map(int.parse).toList() ?? [];
    _authToken = prefs.getString('auth_token');
    _displayName = prefs.getString('display_name');
    _isSubscribed = prefs.getBool('is_subscribed') ?? false;
    notifyListeners();

    if (isLoggedIn) {
      await refreshSubscriptionStatus();
    }
  }

  Future<void> refreshSubscriptionStatus() async {
    if (!isLoggedIn) return;
    try {
      final response = await http
          .get(
            Uri.parse('${AnalyticsService.baseUrl}/api/auth/me/'),
            headers: {'Authorization': 'Token $_authToken'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final bool active = data['is_subscribed'] ?? false;
        final String newName = data['display_name'] ?? _displayName ?? '';

        if (active != _isSubscribed || newName != _displayName) {
          _isSubscribed = active;
          if (newName.isNotEmpty) _displayName = newName;
          notifyListeners();

          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('is_subscribed', active);
          if (newName.isNotEmpty) {
            await prefs.setString('display_name', newName);
          }
        }
      }
    } catch (e) {
      debugPrint('Subscription status sync error: $e');
    }
  }

  Future<void> setAuthSession({
    required String token,
    required String displayName,
    bool isSubscribed = false,
  }) async {
    _authToken = token;
    _displayName = displayName;
    _isSubscribed = isSubscribed;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    await prefs.setString('display_name', displayName);
    await prefs.setBool('is_subscribed', isSubscribed);
  }

  Future<void> setSubscriptionStatus(bool subscribed) async {
    _isSubscribed = subscribed;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_subscribed', subscribed);
  }

  Future<void> clearAuthSession() async {
    _authToken = null;
    _displayName = null;
    _isSubscribed = false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('display_name');
    await prefs.remove('is_subscribed');
  }

  Future<void> setFontSize(double size) async {
    _fontSize = size;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('font_size', size);
  }

  bool isFavorite(int hymnNumber) => _favoriteHymnNumbers.contains(hymnNumber);

  Future<void> toggleFavorite(int hymnNumber) async {
    if (_favoriteHymnNumbers.contains(hymnNumber)) {
      _favoriteHymnNumbers.remove(hymnNumber);
    } else {
      _favoriteHymnNumbers.add(hymnNumber);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorites', _favoriteHymnNumbers.map((e) => e.toString()).toList());
  }
}