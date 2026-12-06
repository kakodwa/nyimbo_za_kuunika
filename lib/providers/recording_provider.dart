import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../services/community_api_service.dart';

class HymnRecordingItem {
  final int id;
  final int hymnNumber;
  final String singerName;
  final String congregation;
  final String audioUrl;
  final int durationSeconds;
  int likesCount;
  bool isLiked;
  final DateTime createdAt;

  HymnRecordingItem({
    required this.id,
    required this.hymnNumber,
    required this.singerName,
    required this.congregation,
    required this.audioUrl,
    required this.durationSeconds,
    required this.likesCount,
    required this.isLiked,
    required this.createdAt,
  });

  factory HymnRecordingItem.fromJson(Map<String, dynamic> json) {
    return HymnRecordingItem(
      id: json['id'],
      hymnNumber: json['hymn_number'],
      singerName: json['singer_name'],
      congregation: json['congregation'] ?? '',
      audioUrl: json['audio_url'] ?? '',
      durationSeconds: json['duration_seconds'] ?? 0,
      likesCount: json['likes_count'] ?? 0,
      isLiked: json['is_liked'] ?? false,
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

class RecordingProvider extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  int? _currentlyPlayingId;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasNextPage = false;
  int _currentPage = 1;
  int _currentHymnNumber = 0;
  String _sortBy = 'top';
  List<HymnRecordingItem> _recordings = [];

  List<HymnRecordingItem> get recordings => _recordings;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasNextPage => _hasNextPage;
  String get sortBy => _sortBy;
  int? get currentlyPlayingId => _currentlyPlayingId;
  bool get isPlaying => _isPlaying;

  RecordingProvider() {
    _player.playerStateStream.listen((state) {
      _isPlaying = state.playing;
      if (state.processingState == ProcessingState.completed) {
        _isPlaying = false;
        _currentlyPlayingId = null;
      }
      notifyListeners();
    });
  }

  Future<void> fetchRecordings({
    required int hymnNumber,
    String? sort,
    String? token,
  }) async {
    _currentHymnNumber = hymnNumber;
    if (sort != null) _sortBy = sort;
    _currentPage = 1;
    _hasNextPage = false;
    _isLoading = true;
    notifyListeners();

    try {
      final dynamic response = await CommunityApiService.fetchRecordings(
        hymnNumber: hymnNumber,
        sort: _sortBy,
        page: 1,
        token: token,
      );

      if (response is Map) {
        final List rawList = response['recordings'] ?? [];
        _recordings = rawList
            .map<HymnRecordingItem>(
              (e) => HymnRecordingItem.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        _hasNextPage = response['has_next'] ?? false;
      } else if (response is List) {
        _recordings = response
            .map<HymnRecordingItem>(
              (e) => HymnRecordingItem.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        _hasNextPage = false;
      }
    } catch (e) {
      debugPrint('Error fetching recordings: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreRecordings({String? token}) async {
    if (_isLoading || _isLoadingMore || !_hasNextPage) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final nextPage = _currentPage + 1;
      final dynamic response = await CommunityApiService.fetchRecordings(
        hymnNumber: _currentHymnNumber,
        sort: _sortBy,
        page: nextPage,
        token: token,
      );

      if (response is Map) {
        final List rawList = response['recordings'] ?? [];
        final newItems = rawList
            .map<HymnRecordingItem>(
              (e) => HymnRecordingItem.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();

        final existingIds = _recordings.map((r) => r.id).toSet();
        _recordings.addAll(newItems.where((r) => !existingIds.contains(r.id)));
        _currentPage = nextPage;
        _hasNextPage = response['has_next'] ?? false;
      }
    } catch (e) {
      debugPrint('Error loading more recordings: $e');
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> togglePlay(HymnRecordingItem item) async {
    if (_currentlyPlayingId == item.id && _isPlaying) {
      await _player.pause();
    } else if (_currentlyPlayingId == item.id && !_isPlaying) {
      await _player.play();
    } else {
      if (item.audioUrl.isEmpty) return;
      _currentlyPlayingId = item.id;
      notifyListeners();
      await _player.setUrl(item.audioUrl);
      await _player.play();
    }
  }

  Future<void> stopPlayback() async {
    await _player.stop();
    _currentlyPlayingId = null;
    _isPlaying = false;
    notifyListeners();
  }

  Future<bool> toggleLike(HymnRecordingItem item, String token) async {
    final originalLiked = item.isLiked;
    final originalCount = item.likesCount;

    item.isLiked = !originalLiked;
    item.likesCount += item.isLiked ? 1 : -1;
    if (_sortBy == 'top') {
      _recordings.sort((a, b) => b.likesCount.compareTo(a.likesCount));
    }
    notifyListeners();

    try {
      final data = await CommunityApiService.toggleLike(
        recordingId: item.id,
        token: token,
      );
      if (data != null) {
        item.isLiked = data['is_liked'];
        item.likesCount = data['likes_count'];
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('Like error: $e');
    }

    item.isLiked = originalLiked;
    item.likesCount = originalCount;
    notifyListeners();
    return false;
  }

  Future<bool> uploadAndSubmitRecording({
    required Uint8List audioBytes,
    required String fileName,
    required int hymnNumber,
    required int durationSeconds,
    required String token,
  }) async {
    try {
      return await CommunityApiService.uploadAndSubmitRecording(
        audioBytes: audioBytes,
        fileName: fileName,
        hymnNumber: hymnNumber,
        durationSeconds: durationSeconds,
        token: token,
      );
    } catch (e) {
      debugPrint('Upload error: $e');
      return false;
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }
}