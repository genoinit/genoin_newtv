import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../models/channel.dart';
import 'loading_overlay.dart' as loader;
import 'error_overlay.dart' as err;
import 'player_controls.dart';
import '../utils/storage.dart';
import '../services/pip_service.dart';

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
  final String? epgText;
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
  State<VideoPlayerWidget> createState() => VideoPlayerWidgetState();
}

class VideoPlayerWidgetState extends State<VideoPlayerWidget> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isLoading = false;
  bool _isError = false;
  String _errorTitle = 'Connection Error';
  String _errorSubtext = 'Switching channel...';
  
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

  int _secondsRemaining = 10;
  Timer? _loadTimer;
  double _loadProgress = 1.0;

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

  Map<String, String> _hlsQualities = {};
  String _currentQuality = 'Auto';

  void togglePlayPause() {
    if (_controller == null) return;
    setState(() {
      if (_controller!.value.isPlaying) {
        _controller!.pause();
        PipService.updatePlaybackState(false);
      } else {
        _controller!.play();
        PipService.updatePlaybackState(true);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _showControls = widget.isListPanelOpen;
    _initPlayer();
  }

  @override
  void didUpdateWidget(VideoPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListPanelOpen && !_showControls) {
      _updateControlsVisibility(true);
      _startControlsTimer();
    }
    
    if (oldWidget.channel.name != widget.channel.name ||
        oldWidget.channel.urls.firstOrNull != widget.channel.urls.firstOrNull) {
      _initPlayer();
    } else {
      if (oldWidget.isMuted != widget.isMuted || oldWidget.volume != widget.volume) {
        _controller?.setVolume(widget.isMuted ? 0.0 : widget.volume);
      }
    }
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    _loadTimer?.cancel();
    _bufferTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  void _startControlsTimer() {
    _controlsTimer?.cancel();
    _controlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        _updateControlsVisibility(false);
      }
    });
  }

  void _onTapVideo() {
    _updateControlsVisibility(!_showControls);
    if (_showControls) {
      _startControlsTimer();
    } else {
      _controlsTimer?.cancel();
    }
  }

  Future<void> _initPlayer() async {
    _loadTimer?.cancel();
    _bufferTimer?.cancel();
    _controlsTimer?.cancel();

    setState(() {
      _isInitialized = false;
      _isLoading = true;
      _isError = false;
      _isBuffering = false;
      _secondsRemaining = 10;
      _loadProgress = 1.0;
      _hlsQualities = {};
      _currentQuality = 'Auto';
    });

    _startControlsTimer();

    _loadTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsRemaining > 1) {
        setState(() {
          _secondsRemaining--;
          _loadProgress = _secondsRemaining / 10.0;
        });
      } else {
        _loadTimer?.cancel();
        _handleTimeout();
      }
    });

    final currentUrl = widget.channel.streamUrl;
    if (currentUrl.isEmpty) {
      _handleError('Invalid Channel Link', 'No stream URL provided for this channel.', tryNextUrl: true);
      return;
    }

    final Uri videoUri = Uri.parse(currentUrl);

    final oldController = _controller;
    _controller = VideoPlayerController.networkUrl(
      videoUri,
      videoPlayerOptions: VideoPlayerOptions(
        mixWithOthers: true,
        allowBackgroundPlayback: true,
      ),
    );

    try {
      await _controller!.initialize();
      if (oldController != null) {
        await oldController.dispose();
      }
    } catch (e) {
      if (oldController != null) {
        await oldController.dispose();
      }
      _handleError('Playback Error', 'Failed to load video stream.', tryNextUrl: true);
      return;
    }

    if (!mounted) return;

    _loadTimer?.cancel();

    await _controller!.setVolume(widget.isMuted ? 0.0 : widget.volume);
    await _controller!.play();
    PipService.updatePlaybackState(true);

    _controller!.addListener(_videoListener);

    setState(() {
      _isInitialized = true;
      _isLoading = false;
      _isError = false;
    });

    widget.onPlaybackStarted?.call();
  }

  Future<void> _changeQuality(String quality) async {
    if (quality == _currentQuality) return;

    final targetUrl = quality == 'Auto' ? widget.channel.streamUrl : _hlsQualities[quality];
    if (targetUrl == null) return;

    setState(() {
      _currentQuality = quality;
      _isLoading = true;
    });

    try {
      final Uri videoUri = Uri.parse(targetUrl);
      final oldController = _controller;
      _controller = VideoPlayerController.networkUrl(videoUri);
      await _controller!.initialize();
      if (oldController != null) {
        await oldController.dispose();
      }
      await _controller!.setVolume(widget.isMuted ? 0.0 : widget.volume);
      await _controller!.play();
      _controller!.addListener(_videoListener);

      setState(() {
        _isInitialized = true;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _videoListener() {
    if (!mounted || _controller == null) return;

    final value = _controller!.value;

    if (value.hasError) {
      _handleError('Stream Failure', 'The broadcast link encountered a network error.', tryNextUrl: true);
      return;
    }

    if (value.isBuffering && !_isBuffering) {
      _isBuffering = true;
      _bufferTimer?.cancel();
      _bufferTimer = Timer(const Duration(seconds: 12), () {
        if (mounted && _isBuffering) {
          _handleError('Buffer Timeout', 'Broadcast buffer timed out.', tryNextUrl: true);
        }
      });
    } else if (!value.isBuffering && _isBuffering) {
      _isBuffering = false;
      _bufferTimer?.cancel();
    }
  }

  void _handleTimeout() {
    _handleError('Timeout Exceeded', 'Server response took too long.', tryNextUrl: true);
  }

  void _handleError(String title, String subtext, {required bool tryNextUrl}) {
    _loadTimer?.cancel();
    _bufferTimer?.cancel();
    _controller?.removeListener(_videoListener);

    if (mounted) {
      setState(() {
        _isInitialized = false;
        _isLoading = false;
        _isError = true;
        _errorTitle = title;
        _errorSubtext = subtext;
      });
    }

    widget.onError(title, subtext, tryNextUrl);
  }

  void _toggleFullscreen() {
    if (widget.isMobile) {
      if (_isFullscreen) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
        ]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      } else {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      }
    } else {
      setState(() {
        _isDesktopFullscreen = !_isDesktopFullscreen;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final videoWidth = _controller?.value.size.width ?? 1920.0;
    final videoHeight = _controller?.value.size.height ?? 1080.0;

    final watermarkRight = _isFullscreen ? 20.0 + MediaQuery.of(context).padding.right : 16.0;
    final watermarkBottom = _isFullscreen ? 75.0 + MediaQuery.of(context).padding.bottom : 20.0;

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: GestureDetector(
        onTap: _onTapVideo,
        behavior: HitTestBehavior.opaque,
        child: Container(
          color: Colors.black,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            fit: StackFit.expand,
            children: [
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

              if (_isLoading)
                loader.LoadingOverlay(
                  channelName: widget.channel.name,
                  channelLogo: widget.channel.logo,
                  secondsRemaining: _secondsRemaining,
                  progress: _loadProgress,
                  epgProgram: widget.epgText,
                ),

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
                    onPlayPauseToggle: togglePlayPause,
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
                    onEnterPip: widget.isMobile
                        ? () {
                            PipService.enterPipMode(
                              isPlaying: _controller?.value.isPlaying ?? true,
                            );
                          }
                        : null,
                    epgText: widget.epgText,
                    currentQuality: _currentQuality,
                    availableQualities: _hlsQualities.keys.toList(),
                    onQualityChanged: _changeQuality,
                    autoSwitchingEnabled: AppStorage.isAutoSwitchingEnabled(),
                    onAutoSwitchingToggle: _toggleAutoSwitching,
                  ),
                ),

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
                        onTap: () {
                          final total = widget.channel.urls.length;
                          final nextIndex = (widget.channel.currentUrlIndex + 1) % total;
                          setState(() {
                            widget.channel.currentUrlIndex = nextIndex;
                            _isError = false;
                          });
                          _initPlayer();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1C1917).withOpacity(0.85),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.5), width: 1.0),
                            boxShadow: const [
                              BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2)),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.dns_rounded, color: Color(0xFFF59E0B), size: 12),
                              const SizedBox(width: 4),
                              Text(
                                'Server ${widget.channel.currentUrlIndex + 1}/${widget.channel.urls.length}',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Icons.swap_horiz_rounded, color: Color(0xFFF59E0B), size: 12),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              if (widget.externalErrorTitle != null && widget.externalErrorSubtext != null)
                err.ErrorOverlay(
                  message: widget.externalErrorTitle!,
                  submessage: widget.externalErrorSubtext!,
                  onRetry: _initPlayer,
                  onNext: widget.onNextChannel,
                )
              else if (_isError)
                err.ErrorOverlay(
                  message: _errorTitle,
                  submessage: _errorSubtext,
                  onRetry: _initPlayer,
                  onNext: widget.onNextChannel,
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _toggleAutoSwitching() {
    final nextState = !AppStorage.isAutoSwitchingEnabled();
    AppStorage.setAutoSwitchingEnabled(nextState);
    setState(() {});
  }
}
