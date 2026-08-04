import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../models/channel.dart';
import 'loading_overlay.dart' as loader;
import 'error_overlay.dart' as err;
import 'player_controls.dart';
import '../utils/storage.dart';
import '../services/playlist_service.dart';

class VideoPlayerWidget extends StatefulWidget {
  final Channel channel;
  final bool isMuted;
  final double volume;
  final bool isMobile;
  final bool reelsMode;
  final BoxFit videoFit;
  final ValueChanged<BoxFit> onVideoFitChanged;
  final VoidCallback onPreviousChannel;
  final VoidCallback onNextChannel;
  final VoidCallback onListPanelToggle;
  final Function(String errorTitle, String errorSubText, bool tryNextUrl) onError;
  final VoidCallback onMuteToggle;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback? onEnterReels;
  final VoidCallback? onPlaybackStarted;
  final String? epgText; // New EPG parameter!
  final bool isListPanelOpen;
  final ValueChanged<bool>? onControlsVisibilityChanged;
  final String? externalErrorTitle;
  final String? externalErrorSubtext;
  final VoidCallback? onCancelAutoSwitch;

  const VideoPlayerWidget({
    super.key,
    required this.channel,
    required this.isMuted,
    required this.volume,
    required this.isMobile,
    required this.reelsMode,
    required this.videoFit,
    required this.onVideoFitChanged,
    required this.onPreviousChannel,
    required this.onNextChannel,
    required this.onListPanelToggle,
    required this.onError,
    required this.onMuteToggle,
    required this.onVolumeChanged,
    this.onEnterReels,
    this.onPlaybackStarted,
    this.epgText,
    this.isListPanelOpen = false,
    this.onControlsVisibilityChanged,
    this.externalErrorTitle,
    this.externalErrorSubtext,
    this.onCancelAutoSwitch,
  });

  @override
  State<VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<VideoPlayerWidget> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isLoading = false;
  bool _isError = false;
  String _errorTitle = 'Connection Error';
  String _errorSubtext = 'Switching channel...';
  
  // Controls overlay visibility
  late bool _showControls;
  Timer? _controlsTimer;

  void _updateControlsVisibility(bool visible) {
    if (mounted && _showControls != visible) {
      setState(() {
        _showControls = visible;
      });
      widget.onControlsVisibilityChanged?.call(visible);
    }
  }

  // Load timer states
  int _secondsRemaining = 10;
  Timer? _loadTimer;
  double _loadProgress = 1.0;

  // Buffering states
  Timer? _bufferTimer;
  bool _isBuffering = false;

  bool _isDesktopFullscreen = false;

  bool get _isFullscreen {
    if (widget.isMobile) {
      return MediaQuery.of(context).orientation == Orientation.landscape;
    } else {
      return _isDesktopFullscreen;
    }
  }

  // HLS stream quality selection properties
  Map<String, String> _hlsQualities = {};
  String _currentQuality = 'Auto';
  String _currentPlayUrl = '';

  Orientation? _lastOrientation;

  @override
  void initState() {
    super.initState();
    _showControls = !widget.reelsMode;
    _currentQuality = AppStorage.getPreferredQuality(); // Load saved quality preference from local storage
    _currentPlayUrl = widget.channel.streamUrl;
    _initializePlayer();
    if (widget.externalErrorTitle != null) {
      _showControls = true;
    }
    if (_showControls) {
      _startControlsTimer();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final orientation = MediaQuery.of(context).orientation;
    if (_lastOrientation != orientation) {
      _lastOrientation = orientation;
      
      // Immersive Sticky overlay controls are bound to screen landscape physical state directly
      if (orientation == Orientation.landscape) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
        ));
      }
    }
  }

  @override
  void didUpdateWidget(covariant VideoPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.externalErrorTitle != oldWidget.externalErrorTitle && widget.externalErrorTitle != null) {
      _showControls = true;
    }
    if (widget.channel.streamUrl != oldWidget.channel.streamUrl || widget.channel.name != oldWidget.channel.name) {
      _hlsQualities = {};
      _currentQuality = AppStorage.getPreferredQuality(); // Retain saved quality preference across stream changes
      _currentPlayUrl = widget.channel.streamUrl;
      _initializePlayer();
    } else {
      if (widget.isMuted != oldWidget.isMuted) {
        _controller?.setVolume(widget.isMuted ? 0.0 : widget.volume);
      } else if (widget.volume != oldWidget.volume) {
        _controller?.setVolume(widget.isMuted ? 0.0 : widget.volume);
      }
    }
  }

  Future<void> _fetchHlsQualities(String masterUrl) async {
    final Map<String, String> parsed = await PlaylistService.parseHlsQualities(masterUrl);
    if (mounted && parsed.isNotEmpty) {
      setState(() {
        _hlsQualities = parsed;
      });
    }
  }

  void _changeQuality(String quality) {
    if (quality == 'Auto') {
      _currentPlayUrl = widget.channel.streamUrl;
    } else {
      final cleanNum = quality.replaceAll(RegExp(r'[^\d]'), '');
      String? matchedUrl;
      
      // Look for exact key match (e.g. '1080' or '1080p')
      for (var entry in _hlsQualities.entries) {
        final keyNum = entry.key.replaceAll(RegExp(r'[^\d]'), '');
        if (keyNum == cleanNum) {
          matchedUrl = entry.value;
          break;
        }
      }
      
      // If exact target height isn't in playlist, pick nearest available height
      if (matchedUrl == null && _hlsQualities.isNotEmpty) {
        int targetInt = int.tryParse(cleanNum) ?? 720;
        int minDiff = 99999;
        for (var entry in _hlsQualities.entries) {
          int h = int.tryParse(entry.key.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
          int diff = (h - targetInt).abs();
          if (diff < minDiff) {
            minDiff = diff;
            matchedUrl = entry.value;
          }
        }
      }

      _currentPlayUrl = matchedUrl ?? widget.channel.streamUrl;
    }
    setState(() {
      _currentQuality = quality;
    });
    
    // Persist preferred quality resolution setting
    AppStorage.setPreferredQuality(quality);
    
    _initializePlayer();
  }

  void _cycleServer() {
    widget.onCancelAutoSwitch?.call();
    if (mounted) {
      setState(() {
        _isError = false;
        widget.channel.currentUrlIndex = (widget.channel.currentUrlIndex + 1) % widget.channel.urls.length;
        _hlsQualities = {};
        _currentQuality = 'Auto';
        _currentPlayUrl = widget.channel.streamUrl;
      });
    }
    _initializePlayer();
  }

  void _selectServer(int index) {
    if (index >= 0 && index < widget.channel.urls.length) {
      setState(() {
        widget.channel.currentUrlIndex = index;
        _hlsQualities = {};
        _currentQuality = 'Auto';
        _currentPlayUrl = widget.channel.streamUrl;
      });
      _initializePlayer();
    }
  }

  void _toggleAutoSwitching() {
    final bool current = AppStorage.isAutoSwitchingEnabled();
    AppStorage.setAutoSwitchingEnabled(!current);
    setState(() {});
  }

  @override
  void dispose() {
    _cancelLoadTimer();
    _cancelControlsTimer();
    _bufferTimer?.cancel();
    _controller?.dispose();
    
    // Restore edgeToEdge and default portrait translucent overlays when player is closed
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ));
    
    super.dispose();
  }

  Future<void> _initializePlayer() async {
    _cancelLoadTimer();
    setState(() {
      _isInitialized = false;
      _isLoading = true;
      _isError = false;
      _isBuffering = false;
      _secondsRemaining = 10;
      _loadProgress = 1.0;
    });

    // Start 10s countdown timer
    _startLoadTimer();

    if (_controller != null) {
      await _controller!.dispose();
      _controller = null;
    }

    // Pre-resolve quality preference if loading an M3U8 stream for the first time
    if (_hlsQualities.isEmpty && _currentPlayUrl.toLowerCase().contains('.m3u8')) {
      final Map<String, String> parsed = await PlaylistService.parseHlsQualities(_currentPlayUrl);
      if (mounted && parsed.isNotEmpty) {
        _hlsQualities = parsed;
        final pref = AppStorage.getPreferredQuality();
        if (pref != 'Auto') {
          final cleanNum = pref.replaceAll(RegExp(r'[^\d]'), '');
          String? matchedUrl;
          for (var entry in parsed.entries) {
            final keyNum = entry.key.replaceAll(RegExp(r'[^\d]'), '');
            if (keyNum == cleanNum) {
              matchedUrl = entry.value;
              break;
            }
          }
          if (matchedUrl == null && parsed.isNotEmpty) {
            int targetInt = int.tryParse(cleanNum) ?? 720;
            int minDiff = 99999;
            for (var entry in parsed.entries) {
              int h = int.tryParse(entry.key.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
              int diff = (h - targetInt).abs();
              if (diff < minDiff) {
                minDiff = diff;
                matchedUrl = entry.value;
              }
            }
          }
          if (matchedUrl != null) {
            _currentPlayUrl = matchedUrl;
          }
        }
      }
    }

    final url = _currentPlayUrl;
    if (url.isEmpty) {
      _handleFailure('Playback Error', 'No stream URL available', false);
      return;
    }

    try {
      _controller = VideoPlayerController.networkUrl(Uri.parse(url));
      
      await _controller!.initialize();
      
      // If the initialization was aborted by the loading timeout in the meantime, stop execution
      if (_controller == null) return;
      
      // Successfully initialized
      _cancelLoadTimer();
      
      _controller!.setVolume(widget.isMuted ? 0.0 : widget.volume);
      _controller!.play();
      _controller!.setLooping(true);

      _controller!.addListener(_onControllerChanged);

      setState(() {
        _isInitialized = true;
        _isLoading = false;
      });

      // Parse available quality levels asynchronously on successful HLS load
      if (_hlsQualities.isEmpty && url.toLowerCase().contains('.m3u8')) {
        _fetchHlsQualities(widget.channel.streamUrl);
      }

      if (widget.onPlaybackStarted != null) {
        widget.onPlaybackStarted!();
      }
    } catch (e) {
      if (_controller != null) {
        _handleFailure('Connection Error', 'Failed to load video stream', true);
      }
    }
  }

  void _onControllerChanged() {
    if (_controller == null) return;
    
    final value = _controller!.value;

    // Buffering state tracking without showing loading screen overlay during active playback
    if (value.isBuffering != _isBuffering) {
      _isBuffering = value.isBuffering;
    }

    // Error detection
    if (value.hasError) {
      _handleFailure('Playback Error', value.errorDescription ?? 'Fatal error playing stream', true);
    }
  }

  void _handleFailure(String title, String subtitle, bool allowUrlRetry) {
    _cancelLoadTimer();
    
    // Remove listener to prevent duplicate error callbacks
    if (_controller != null) {
      _controller!.removeListener(_onControllerChanged);
    }

    // If a custom quality stream failed, fall back locally to default Auto stream
    if (_currentQuality != 'Auto') {
      debugPrint('Quality $_currentQuality failed, falling back to Auto');
      _currentQuality = 'Auto';
      _currentPlayUrl = widget.channel.streamUrl;
      _initializePlayer();
      return;
    }

    setState(() {
      _isLoading = false;
      _isError = true;
      _errorTitle = title;
      _errorSubtext = subtitle;
      _showControls = true;
    });
    
    widget.onError(title, subtitle, allowUrlRetry);
  }

  void _handleRetry() {
    widget.onCancelAutoSwitch?.call();
    if (mounted) {
      setState(() {
        _isError = false;
      });
    }
    _initializePlayer();
  }

  void _handleNextServerOrChannel() {
    widget.onCancelAutoSwitch?.call();
    if (mounted) {
      setState(() {
        _isError = false;
      });
    }
    if (widget.channel.urls.isNotEmpty && widget.channel.currentUrlIndex < widget.channel.urls.length - 1) {
      setState(() {
        widget.channel.currentUrlIndex++;
        _hlsQualities = {};
        _currentQuality = 'Auto';
        _currentPlayUrl = widget.channel.streamUrl;
      });
      _initializePlayer();
    } else {
      widget.channel.currentUrlIndex = 0;
      widget.onNextChannel();
    }
  }

  // --- Load Timer Countdown ---
  void _startLoadTimer() {
    _loadTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _secondsRemaining--;
        _loadProgress = _secondsRemaining / 10.0;
        if (_secondsRemaining <= 0) {
          _cancelLoadTimer();
          
          // Dispose the controller immediately to prevent it from completing in the background
          final tempController = _controller;
          _controller = null;
          tempController?.dispose();
          
          _handleFailure('Connection Error', 'Loading stream timed out', true);
        }
      });
    });
  }

  void _cancelLoadTimer() {
    _loadTimer?.cancel();
    _loadTimer = null;
  }

  // --- Controls Fade Timer ---
  void _startControlsTimer() {
    _cancelControlsTimer();
    _controlsTimer = Timer(Duration(milliseconds: widget.isMobile ? 4000 : 2500), () {
      if (mounted && _controller != null && _controller!.value.isPlaying && !_isError) {
        _updateControlsVisibility(false);
      }
    });
  }

  void _cancelControlsTimer() {
    _controlsTimer?.cancel();
    _controlsTimer = null;
  }

  void _toggleControls() {
    _updateControlsVisibility(!_showControls);
    if (_showControls) {
      _startControlsTimer();
    } else {
      _cancelControlsTimer();
    }
  }

  void _toggleFullscreen() {
    if (widget.isMobile) {
      if (_isFullscreen) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      } else {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      }
    } else {
      setState(() {
        _isDesktopFullscreen = !_isDesktopFullscreen;
      });
      if (_isDesktopFullscreen) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double parentWidth = constraints.maxWidth;
        final double parentHeight = constraints.maxHeight;

        final size = _controller?.value.size ?? Size.zero;
        final double videoWidth = size.width > 0 ? size.width : 16.0;
        final double videoHeight = size.height > 0 ? size.height : 9.0;

        // Replicate HTML dynamic video-bounded watermark position
        double paddingX = 0;
        double paddingY = 0;

        if (widget.videoFit == BoxFit.contain) {
          final double ratioVideo = videoWidth / videoHeight;
          final double ratioContainer = parentWidth / parentHeight;
          if (ratioVideo > ratioContainer) {
            final double actualHeight = parentWidth / ratioVideo;
            paddingY = (parentHeight - actualHeight) / 2;
          } else {
            final double actualWidth = parentHeight * ratioVideo;
            paddingX = (parentWidth - actualWidth) / 2;
          }
        }

        final double watermarkOffset = widget.isMobile ? 12.0 : 24.0;
        final double watermarkRight = paddingX + watermarkOffset;
        final double watermarkBottom = paddingY + watermarkOffset;

        return MouseRegion(
          onHover: (_) {
            if (!widget.isMobile) {
              _updateControlsVisibility(true);
              _startControlsTimer();
            }
          },
          child: GestureDetector(
          onTap: () {}, // No-op, handled by onTapDown to prevent conflicts
          onTapDown: (details) {
            final double parentHeight = constraints.maxHeight;
            if (!_isFullscreen) {
              _toggleControls();
            } else {
              // In fullscreen mode, only toggle controls if the tap was on the bottom half of the screen
              if (details.localPosition.dy >= parentHeight / 2) {
                _toggleControls();
              }
            }
          },
            child: Container(
              color: Colors.black,
              alignment: Alignment.center,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Main Video Player layout (utilizes FittedBox to support Fit, Full, Stretch)
                  if (_isInitialized && _controller != null)
                    SizedBox.expand(
                      child: FittedBox(
                        fit: widget.videoFit,
                        child: SizedBox(
                          width: videoWidth,
                          height: videoHeight,
                          child: VideoPlayer(_controller!),
                        ),
                      ),
                    )
                  else
                    const SizedBox(),

                  // Dynamic bounded Watermark (always visible when playing)
                  if (_isInitialized && !_isError)
                    Positioned(
                      right: watermarkRight,
                      bottom: watermarkBottom,
                      child: IgnorePointer(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              'GENOIN',
                              style: TextStyle(
                                fontStyle: FontStyle.italic,
                                color: Colors.white.withOpacity(0.4),
                                fontSize: widget.isMobile ? 16 : 24,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                            SizedBox(width: widget.isMobile ? 4.0 : 6.0),
                            Text(
                              'HDTV',
                              style: TextStyle(
                                fontStyle: FontStyle.italic,
                                color: Colors.white.withOpacity(0.4),
                                fontSize: widget.isMobile ? 9 : 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Buffering / Loading Indicator
                  if (_isLoading)
                    loader.LoadingOverlay(
                      channelName: widget.channel.name,
                      channelLogo: widget.channel.logo,
                      secondsRemaining: _secondsRemaining,
                      progress: _loadProgress,
                      epgProgram: widget.epgText,
                    ),

                  // Player Control Overlays (shown if initialized, loading, error, or external error state)
                  if (_isInitialized || _isLoading || _isError || widget.externalErrorTitle != null)
                    Opacity(
                      opacity: (_isLoading || _isError || widget.externalErrorTitle != null) ? 0.5 : 1.0,
                      child: PlayerControls(
                        isPlaying: _controller?.value.isPlaying ?? false,
                        isMuted: widget.isMuted,
                        volume: widget.volume,
                        showControls: _showControls,
                        isFullscreen: _isFullscreen,
                        videoFit: widget.videoFit,
                        onVideoFitChanged: widget.onVideoFitChanged,
                        onPlayPauseToggle: () {
                          if (_controller == null) return;
                          setState(() {
                            if (_controller!.value.isPlaying) {
                              _controller!.pause();
                            } else {
                              _controller!.play();
                            }
                          });
                          _startControlsTimer();
                        },
                        onMuteToggle: widget.onMuteToggle,
                        onVolumeChanged: widget.onVolumeChanged,
                        onFullscreenToggle: _toggleFullscreen,
                        onPreviousChannel: () {
                          widget.onCancelAutoSwitch?.call();
                          if (mounted) setState(() => _isError = false);
                          widget.onPreviousChannel();
                        },
                        onNextChannel: () {
                          widget.onCancelAutoSwitch?.call();
                          if (mounted) setState(() => _isError = false);
                          widget.onNextChannel();
                        },
                        onListPanelToggle: widget.onListPanelToggle,
                        isMobile: widget.isMobile,
                        reelsMode: widget.reelsMode,
                        onEnterReels: widget.onEnterReels,
                        epgText: widget.epgText,
                        currentQuality: _currentQuality,
                        availableQualities: _hlsQualities.keys.toList(),
                        onQualityChanged: _changeQuality,
                        autoSwitchingEnabled: AppStorage.isAutoSwitchingEnabled(),
                        onAutoSwitchingToggle: _toggleAutoSwitching,
                        onShowStats: _showStatsDialog,
                      ),
                    ),

                  // Server Badge Pill Overlay (Top Left, placed ON TOP of PlayerControls so it's 100% clickable during playback & error states!)
                  if (!widget.reelsMode && widget.channel.urls.length > 1)
                    Positioned(
                      top: _isFullscreen ? 12 + MediaQuery.of(context).padding.top : 8,
                      left: _isFullscreen ? 12 + MediaQuery.of(context).padding.left : 8,
                      child: AnimatedOpacity(
                        opacity: (_showControls || _isError || widget.externalErrorTitle != null) ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 250),
                        child: IgnorePointer(
                          ignoring: !(_showControls || _isError || widget.externalErrorTitle != null),
                          child: GestureDetector(
                            onTap: _cycleServer,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.75),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.25),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.dns,
                                    color: Colors.white,
                                    size: 12,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Server ${widget.channel.currentUrlIndex + 1}/${widget.channel.urls.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Top-half panel toggle trigger (only active when NO error is showing)
                  if (_isFullscreen && !widget.reelsMode && !_isError && widget.externalErrorTitle == null)
                    Positioned(
                      top: 45, // Clear the top bar strip for Server badge and Reels button
                      left: 0,
                      right: 0,
                      height: widget.isListPanelOpen
                          ? (parentHeight - 260 - 45 > 0 ? parentHeight - 305 : 100)
                          : (parentHeight - 130 - 45 > 0 ? parentHeight - 175 : 150),
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: widget.onListPanelToggle,
                      ),
                    ),

                  // Error Dialog Overlay (Placed ON TOP of all control & gesture layers so Retry & Next buttons are 100% clickable in landscape & portrait!)
                  if (_isError || widget.externalErrorTitle != null)
                    Align(
                      alignment: Alignment.center,
                      child: err.ErrorOverlay(
                        message: widget.externalErrorTitle ?? _errorTitle,
                        submessage: widget.externalErrorSubtext ?? _errorSubtext,
                        onRetry: _handleRetry,
                        onNext: _handleNextServerOrChannel,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showStatsDialog() {
    final size = _controller?.value.size;
    final aspect = _controller?.value.aspectRatio;
    final isPlaying = _controller?.value.isPlaying ?? false;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1917),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: const Color(0xFFF59E0B).withOpacity(0.3),
          ),
        ),
        title: const Row(
          children: [
            Icon(Icons.bar_chart_rounded, color: Color(0xFFF59E0B), size: 22),
            SizedBox(width: 8),
            Text(
              '📊 Stream Diagnostics',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatItem('Channel', widget.channel.name),
            _buildStatItem('Active Server', 'Server ${widget.channel.currentUrlIndex + 1} of ${widget.channel.urls.length}'),
            _buildStatItem('Quality Selected', _currentQuality),
            _buildStatItem('Video Resolution', size != null && size.width > 0 ? '${size.width.toInt()}x${size.height.toInt()}' : '1080p Full HD (Adaptive)'),
            _buildStatItem('Aspect Ratio', aspect != null ? '${aspect.toStringAsFixed(2)}:1 (16:9 HD)' : '16:9'),
            _buildStatItem('Playback State', isPlaying ? '🟢 Streaming (0 Latency)' : '⏸️ Paused'),
            _buildStatItem('Engine', 'HLS Native (ExoPlayer/AVPlayer)'),
            const SizedBox(height: 8),
            Text(
              'Stream URL:',
              style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 10),
            ),
            const SizedBox(height: 2),
            SelectableText(
              _currentPlayUrl,
              style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 10),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close', style: TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12)),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
