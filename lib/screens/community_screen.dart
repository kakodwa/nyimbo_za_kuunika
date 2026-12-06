import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/hymn_provider.dart';
import '../providers/recording_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/sort_pill_toggle.dart';
import '../utils/app_theme.dart';
import 'auth_screen.dart';
import 'hymn_detail_screen.dart';

class CommunityScreen extends StatefulWidget {
  final ScrollController? scrollController;

  const CommunityScreen({Key? key, this.scrollController}) : super(key: key);

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  bool _isCheckingStatus = false;
  late final ScrollController _scrollController;
  bool _ownsScrollController = false;

  @override
  void initState() {
    super.initState();
    if (widget.scrollController != null) {
      _scrollController = widget.scrollController!;
    } else {
      _scrollController = ScrollController();
      _ownsScrollController = true;
    }
    _scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final settings = Provider.of<SettingsProvider>(context, listen: false);
      if (settings.isLoggedIn) {
        await settings.refreshSubscriptionStatus();
        if (mounted && settings.isSubscribed) {
          Provider.of<RecordingProvider>(context, listen: false).fetchRecordings(
            hymnNumber: 0,
            sort: 'newest',
            token: settings.authToken,
          );
        }
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 250) {
      final settings = Provider.of<SettingsProvider>(context, listen: false);
      Provider.of<RecordingProvider>(context, listen: false)
          .loadMoreRecordings(token: settings.authToken);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    if (_ownsScrollController) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  Future<void> _openAuthAndRefresh(SettingsProvider settings) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
    if (!mounted) return;
    if (settings.isLoggedIn) {
      await settings.refreshSubscriptionStatus();
      if (mounted && settings.isSubscribed) {
        Provider.of<RecordingProvider>(context, listen: false).fetchRecordings(
          hymnNumber: 0,
          sort: 'newest',
          token: settings.authToken,
        );
      }
    }
  }

  Future<void> _manualRefreshStatus(SettingsProvider settings) async {
    setState(() => _isCheckingStatus = true);
    await settings.refreshSubscriptionStatus();
    if (!mounted) return;
    setState(() => _isCheckingStatus = false);

    if (settings.isSubscribed) {
      Provider.of<RecordingProvider>(context, listen: false).fetchRecordings(
        hymnNumber: 0,
        sort: 'newest',
        token: settings.authToken,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No active Choir & Community Pass found for this account yet.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final recProvider = Provider.of<RecordingProvider>(context);
    final hymnProvider = Provider.of<HymnProvider>(context);
    final settings = Provider.of<SettingsProvider>(context);

    // 1. Not logged in
    if (!settings.isLoggedIn) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_person_rounded, size: 56, color: AppTheme.zecBlue),
              const SizedBox(height: 16),
              const Text(
                'Community Recordings',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.zecBlue),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sign in with your account to access choir and community hymn recordings.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.zecBlue,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.login, color: Colors.white),
                label: const Text('Sign In to Continue', style: TextStyle(color: Colors.white)),
                onPressed: () => _openAuthAndRefresh(settings),
              ),
            ],
          ),
        ),
      );
    }

    // 2. Logged in, not subscribed (Google Play Consumption-Only compliant view)
    if (!settings.isSubscribed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.zecBlue.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.music_note_rounded, size: 48, color: AppTheme.zecBlue),
              ),
              const SizedBox(height: 16),
              const Text(
                'Choir & Community Pass',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.zecBlue),
              ),
              const SizedBox(height: 10),
              const Text(
                'Community recording and playback is available to active Choir & Community Pass members.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, height: 1.5),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: _isCheckingStatus
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, color: AppTheme.zecBlue),
                label: const Text(
                  'Refresh Membership Status',
                  style: TextStyle(color: AppTheme.zecBlue, fontWeight: FontWeight.bold),
                ),
                onPressed: _isCheckingStatus ? null : () => _manualRefreshStatus(settings),
              ),
            ],
          ),
        ),
      );
    }

    // 3. Active subscriber view with Infinite Scrolling
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Community Recordings',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.zecBlue),
              ),
              SortPillToggle(
                selectedValue: recProvider.sortBy,
                options: const [
                  SortOption(value: 'newest', label: 'Newest'),
                  SortOption(value: 'top', label: 'Top'),
                ],
                onChanged: (value) {
                  recProvider.fetchRecordings(
                    hymnNumber: 0,
                    sort: value,
                    token: settings.authToken,
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: recProvider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : recProvider.recordings.isEmpty
                  ? const Center(child: Text('No community recordings yet.'))
                  : RefreshIndicator(
                      onRefresh: () => recProvider.fetchRecordings(
                        hymnNumber: 0,
                        sort: recProvider.sortBy,
                        token: settings.authToken,
                      ),
                      child: ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 80),
                        itemCount: recProvider.recordings.length + (recProvider.isLoadingMore ? 1 : 0),
                        itemBuilder: (context, idx) {
                          if (idx >= recProvider.recordings.length) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }

                          final rec = recProvider.recordings[idx];
                          final isPlaying = recProvider.currentlyPlayingId == rec.id && recProvider.isPlaying;
                          final matchingHymn = hymnProvider.hymns.where((h) => h.number == rec.hymnNumber).firstOrNull;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.zecBlue,
                                child: IconButton(
                                  icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow, color: Colors.white),
                                  onPressed: () => recProvider.togglePlay(rec),
                                ),
                              ),
                              title: Text(
                                matchingHymn != null
                                    ? 'Hymn ${rec.hymnNumber}: ${matchingHymn.title}'
                                    : 'Hymn ${rec.hymnNumber}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                rec.congregation.isNotEmpty
                                    ? 'Recorded by ${rec.singerName} • ${rec.congregation}'
                                    : 'Recorded by ${rec.singerName}',
                              ),
                              onTap: matchingHymn != null
                                  ? () => Navigator.push(
                                        context,
                                        MaterialPageRoute(builder: (_) => HymnDetailScreen(hymn: matchingHymn)),
                                      )
                                  : null,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      rec.isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                                      color: rec.isLiked ? AppTheme.zecGold : Colors.grey,
                                    ),
                                    onPressed: () {
                                      recProvider.toggleLike(rec, settings.authToken!);
                                    },
                                  ),
                                  Text('${rec.likesCount}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}