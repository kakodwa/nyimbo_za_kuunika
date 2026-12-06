import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/hymn_model.dart';
import '../providers/recording_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/text_size_slider.dart';
import '../widgets/sort_pill_toggle.dart';
import '../utils/app_theme.dart';
import 'auth_screen.dart';

class HymnDetailScreen extends StatefulWidget {
  final Hymn hymn;

  const HymnDetailScreen({Key? key, required this.hymn}) : super(key: key);

  @override
  State<HymnDetailScreen> createState() => _HymnDetailScreenState();
}

class _HymnDetailScreenState extends State<HymnDetailScreen> {
  final AudioRecorder _recorder = AudioRecorder();
  final ScrollController _scrollController = ScrollController();
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final settings = Provider.of<SettingsProvider>(context, listen: false);
      if (settings.isLoggedIn) {
        await settings.refreshSubscriptionStatus();
      }
      if (!mounted) return;
      Provider.of<RecordingProvider>(context, listen: false).fetchRecordings(
        hymnNumber: widget.hymn.number,
        token: settings.authToken,
      );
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
    _timer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _recorder.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<bool> _ensureSubscribed(SettingsProvider settings) async {
    if (!settings.isLoggedIn) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
      if (!mounted || !settings.isLoggedIn) return false;
    }

    if (!settings.isSubscribed) {
      await settings.refreshSubscriptionStatus();
      if (!mounted) return false;
    }

    if (settings.isSubscribed) {
      await Provider.of<RecordingProvider>(context, listen: false).fetchRecordings(
        hymnNumber: widget.hymn.number,
        token: settings.authToken,
      );
      return true;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Recording and playback is available to active Choir & Community Pass members.'),
      ),
    );
    return false;
  }

  Future<void> _startRecording() async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (!await _ensureSubscribed(settings)) return;

    try {
      if (await _recorder.hasPermission()) {
        await Provider.of<RecordingProvider>(context, listen: false).stopPlayback();

        String filePath;
        if (kIsWeb) {
          filePath = 'hymn_${widget.hymn.number}_${DateTime.now().millisecondsSinceEpoch}.webm';
        } else {
          final dir = await getTemporaryDirectory();
          filePath = '${dir.path}/hymn_${widget.hymn.number}_${DateTime.now().millisecondsSinceEpoch}.m4a';
        }

        await _recorder.start(
          RecordConfig(
            encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc,
            bitRate: 64000,
          ),
          path: filePath,
        );

        setState(() {
          _isRecording = true;
          _recordSeconds = 0;
        });

        _timer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted) return;
          setState(() => _recordSeconds++);
          if (_recordSeconds >= 300) {
            _stopRecordingAndPreview();
          }
        });
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please allow microphone permission to record hymns.')),
        );
      }
    } catch (e) {
      debugPrint('Recording start error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start recording: $e')),
        );
      }
    }
  }

  Future<void> _stopRecordingAndPreview() async {
    _timer?.cancel();
    final path = await _recorder.stop();
    final recordedDuration = _recordSeconds;
    setState(() => _isRecording = false);

    if (path != null && mounted) {
      _showPreviewDialog(path, recordedDuration);
    }
  }

  void _showPreviewDialog(String recordedPath, int durationSeconds) {
    final previewPlayer = AudioPlayer();
    if (kIsWeb) {
      previewPlayer.setUrl(recordedPath);
    } else {
      previewPlayer.setFilePath(recordedPath);
    }
    bool isUploading = false;

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Preview Recording',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.zecBlue),
                  ),
                  const SizedBox(height: 8),
                  Text('Duration: ${_formatDuration(durationSeconds)}'),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Play'),
                        onPressed: () {
                          previewPlayer.seek(Duration.zero);
                          previewPlayer.play();
                        },
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.stop),
                        label: const Text('Stop'),
                        onPressed: () => previewPlayer.stop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (isUploading)
                    const CircularProgressIndicator()
                  else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              previewPlayer.dispose();
                              Navigator.pop(ctx);
                            },
                            child: const Text('Discard'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.zecBlue),
                            onPressed: () async {
                              setModalState(() => isUploading = true);
                              final settings = Provider.of<SettingsProvider>(context, listen: false);
                              final recProvider = Provider.of<RecordingProvider>(context, listen: false);

                              final Uint8List audioBytes = kIsWeb
                                  ? await http.readBytes(Uri.parse(recordedPath))
                                  : await http.readBytes(Uri.file(recordedPath));

                              final fileName = kIsWeb
                                  ? 'hymn_${widget.hymn.number}.webm'
                                  : 'hymn_${widget.hymn.number}.m4a';

                              final ok = await recProvider.uploadAndSubmitRecording(
                                audioBytes: audioBytes,
                                fileName: fileName,
                                hymnNumber: widget.hymn.number,
                                durationSeconds: durationSeconds,
                                token: settings.authToken!,
                              );

                              previewPlayer.dispose();
                              if (mounted) {
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      ok
                                          ? 'Submitted! Your recording will appear once approved.'
                                          : 'Failed to submit recording. Please try again.',
                                    ),
                                  ),
                                );
                              }
                            },
                            child: const Text('Submit', style: TextStyle(color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatDuration(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final recProvider = Provider.of<RecordingProvider>(context);
    final isFav = settings.isFavorite(widget.hymn.number);
    final currentYear = DateTime.now().year;

    return Scaffold(
      appBar: AppBar(
        title: Text('Nyimbo ${widget.hymn.number}'),
        actions: [
          IconButton(
            icon: Icon(
              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isFav ? Colors.redAccent : Colors.white70,
            ),
            onPressed: () => settings.toggleFavorite(widget.hymn.number),
          ),
          IconButton(
            icon: const Icon(Icons.format_size_rounded),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (_) => const SizedBox(height: 110, child: TextSizeSlider()),
              );
            },
          ),
        ],
      ),

      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppTheme.zecBlue.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppTheme.zecBlue.withOpacity(0.12)),
                    ),
                    child: Text(
                      '${widget.hymn.number}. ${widget.hymn.title}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.zecBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  ...widget.hymn.verses.map((verse) {
                    final isVerseOne = verse.trim().startsWith("1.");
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            verse,
                            style: TextStyle(fontSize: settings.fontSize, height: 1.65),
                          ),
                        ),
                        const SizedBox(height: 14),

                        if (isVerseOne && widget.hymn.chorus != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppTheme.zecGold.withOpacity(0.08),
                              border: const Border(
                                left: BorderSide(color: AppTheme.zecGold, width: 5),
                              ),
                              borderRadius: const BorderRadius.only(
                                topRight: Radius.circular(16),
                                bottomRight: Radius.circular(16),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: const [
                                    Icon(Icons.music_note_rounded, size: 16, color: AppTheme.zecBlue),
                                    SizedBox(width: 4),
                                    Text(
                                      'KORASI',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.zecBlue,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.hymn.chorus!,
                                  style: TextStyle(
                                    fontSize: settings.fontSize,
                                    fontStyle: FontStyle.italic,
                                    height: 1.65,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                      ],
                    );
                  }).toList(),

                  const Divider(height: 36),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Community Recordings',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.zecBlue,
                        ),
                      ),
                      SortPillToggle(
                        selectedValue: recProvider.sortBy,
                        options: const [
                          SortOption(value: 'top', label: 'Top'),
                          SortOption(value: 'newest', label: 'Newest'),
                        ],
                        onChanged: (value) {
                          recProvider.fetchRecordings(
                            hymnNumber: widget.hymn.number,
                            sort: value,
                            token: settings.authToken,
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (recProvider.isLoading)
                    const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                  else if (recProvider.recordings.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'No recordings for this hymn yet. Be the first to record!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else ...[
                    ...recProvider.recordings.map((rec) {
                      final isThisPlaying = recProvider.currentlyPlayingId == rec.id && recProvider.isPlaying;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.zecBlue,
                            child: IconButton(
                              icon: Icon(
                                !settings.isSubscribed
                                    ? Icons.lock_outline
                                    : (isThisPlaying ? Icons.pause : Icons.play_arrow),
                                color: Colors.white,
                              ),
                              onPressed: () async {
                                if (!await _ensureSubscribed(settings)) return;
                                final updatedRec = recProvider.recordings
                                    .where((r) => r.id == rec.id)
                                    .firstOrNull;
                                if (updatedRec != null && updatedRec.audioUrl.isNotEmpty) {
                                  recProvider.togglePlay(updatedRec);
                                }
                              },
                            ),
                          ),
                          title: Text(rec.singerName, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            rec.congregation.isNotEmpty
                                ? '${rec.congregation} • ${_formatDuration(rec.durationSeconds)}'
                                : 'Duration: ${_formatDuration(rec.durationSeconds)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: Icon(
                                  rec.isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                                  color: rec.isLiked ? AppTheme.zecGold : Colors.grey,
                                ),
                                onPressed: () {
                                  if (!settings.isLoggedIn) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const AuthScreen()),
                                    );
                                    return;
                                  }
                                  recProvider.toggleLike(rec, settings.authToken!);
                                },
                              ),
                              Text('${rec.likesCount}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                    if (recProvider.isLoadingMore)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                  ],

                  const SizedBox(height: 30),
                  Center(
                    child: Column(
                      children: [
                        const Text(
                          'Built for ZEC by IKpixels Invt.',
                          style: TextStyle(
                            color: Colors.grey,
                            fontStyle: FontStyle.italic,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '© Mitsidi Synod $currentYear. All Rights Reserved.',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Icon(
                    _isRecording ? Icons.fiber_manual_record : Icons.mic,
                    color: _isRecording ? Colors.red : AppTheme.zecBlue,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _isRecording
                          ? 'Recording... ${_formatDuration(_recordSeconds)}'
                          : 'Sing and record this hymn',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isRecording ? Colors.red : AppTheme.zecBlue,
                    ),
                    onPressed: _isRecording ? _stopRecordingAndPreview : _startRecording,
                    child: Text(
                      _isRecording ? 'Stop' : 'Record',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}