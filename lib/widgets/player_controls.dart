import 'dart:ui';
import 'package:flutter/material.dart';

class PlayerControls extends StatelessWidget {
  final bool isPlaying;
  final bool isMuted;
  final double volume;
  final bool showControls;
  final bool isFullscreen;
  final BoxFit videoFit;
  final ValueChanged<BoxFit> onVideoFitChanged;
  final VoidCallback onPlayPauseToggle;
  final VoidCallback onMuteToggle;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onFullscreenToggle;
  final VoidCallback onPreviousChannel;
  final VoidCallback onNextChannel;
  final VoidCallback onListPanelToggle;
  final bool isMobile;
  final bool reelsMode;
  final String currentQuality;
  final List<String> availableQualities;
  final ValueChanged<String> onQualityChanged;
  final bool autoSwitchingEnabled;
  final VoidCallback onAutoSwitchingToggle;
  final VoidCallback? onEnterReels;
  final VoidCallback? onEnterPip;
  final String? epgText;

  const PlayerControls({
    super.key,
    required this.isPlaying,
    required this.isMuted,
    required this.volume,
    required this.showControls,
    required this.isFullscreen,
    required this.videoFit,
    required this.onVideoFitChanged,
    required this.onPlayPauseToggle,
    required this.onMuteToggle,
    required this.onVolumeChanged,
    required this.onFullscreenToggle,
    required this.onPreviousChannel,
    required this.onNextChannel,
    required this.onListPanelToggle,
    required this.isMobile,
    required this.reelsMode,
    required this.currentQuality,
    required this.availableQualities,
    required this.onQualityChanged,
    required this.autoSwitchingEnabled,
    required this.onAutoSwitchingToggle,
    this.onEnterReels,
    this.onEnterPip,
    this.epgText,
  });

  @override
  Widget build(BuildContext context) {
    final bool showChannelNav = !reelsMode && (isFullscreen || !isMobile);

    return Stack(
      children: [
        // Controls visibility fade
        AnimatedOpacity(
          opacity: showControls ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 250),
          child: IgnorePointer(
            ignoring: !showControls,
            child: Stack(
              children: [
                // Floating Glassmorphic Pill Control Bar
                Positioned(
                  bottom: reelsMode
                      ? (MediaQuery.of(context).orientation == Orientation.landscape ? 12.0 : 125.0) + MediaQuery.of(context).padding.bottom
                      : (isMobile && !isFullscreen)
                          ? 12.0
                          : 24.0 + MediaQuery.of(context).padding.bottom,
                  left: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: () {}, // Swallows taps so they don't toggle overlay
                    child: Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(50.0),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: (isMobile && !isFullscreen) ? 16.0 : 18.0,
                              vertical: (isMobile && !isFullscreen) ? 9.0 : 10.0,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xB31C1917),
                              borderRadius: BorderRadius.circular(50.0),
                              border: Border.all(
                                color: const Color(0x26F59E0B),
                                width: 1.0,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 10,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Left Group: Auto-Switch, Play/Pause, Mute, Volume Slider
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Auto-Switching Toggle Button
                                    GestureDetector(
                                      onTap: onAutoSwitchingToggle,
                                      behavior: HitTestBehavior.opaque,
                                      child: Icon(
                                        autoSwitchingEnabled ? Icons.autorenew : Icons.repeat_one,
                                        color: autoSwitchingEnabled ? const Color(0xFFF59E0B) : Colors.white54,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // Play / Pause Button
                                    GestureDetector(
                                      onTap: onPlayPauseToggle,
                                      behavior: HitTestBehavior.opaque,
                                      child: Icon(
                                        isPlaying ? Icons.pause : Icons.play_arrow,
                                        color: Colors.white,
                                        size: 25,
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // Mute Toggle Button
                                    GestureDetector(
                                      onTap: onMuteToggle,
                                      behavior: HitTestBehavior.opaque,
                                      child: Icon(
                                        isMuted
                                            ? Icons.volume_off
                                            : volume < 0.5
                                                ? Icons.volume_down
                                                : Icons.volume_up,
                                        color: isMuted ? Colors.redAccent : Colors.white,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 6),

                                    // Volume Slider (Desktop / Tablet)
                                    if (isFullscreen || !isMobile)
                                      SizedBox(
                                        width: 78,
                                        height: 26,
                                        child: SliderTheme(
                                          data: SliderTheme.of(context).copyWith(
                                            trackHeight: 3.0,
                                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.0),
                                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 12.0),
                                            activeTrackColor: const Color(0xFFF59E0B),
                                            inactiveTrackColor: Colors.white24,
                                            thumbColor: Colors.white,
                                          ),
                                          child: Slider(
                                            value: isMuted ? 0.0 : volume,
                                            min: 0.0,
                                            max: 1.0,
                                            onChanged: onVolumeChanged,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),

                                const SizedBox(width: 10),

                                // Center Channel Navigation Group
                                if (showChannelNav)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    decoration: BoxDecoration(
                                      border: Border.symmetric(
                                        vertical: BorderSide(
                                          color: Colors.white.withOpacity(0.12),
                                          width: 1.0,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // Previous Channel Button
                                        GestureDetector(
                                          onTap: onPreviousChannel,
                                          behavior: HitTestBehavior.opaque,
                                          child: const Icon(Icons.chevron_left, color: Colors.white, size: 25),
                                        ),
                                        const SizedBox(width: 8),

                                        // Playlist Toggle Button
                                        GestureDetector(
                                          onTap: onListPanelToggle,
                                          behavior: HitTestBehavior.opaque,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0x33F59E0B),
                                              borderRadius: BorderRadius.circular(50),
                                            ),
                                            child: const Icon(Icons.list, color: Color(0xFFF59E0B), size: 26),
                                          ),
                                        ),
                                        const SizedBox(width: 8),

                                        // Next Channel Button
                                        GestureDetector(
                                          onTap: onNextChannel,
                                          behavior: HitTestBehavior.opaque,
                                          child: const Icon(Icons.chevron_right, color: Colors.white, size: 25),
                                        ),
                                      ],
                                    ),
                                  ),

                                const SizedBox(width: 10),

                                // Right Group: Aspect Ratio, Quality Selector, PiP, Fullscreen
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Aspect Ratio Cycle Button
                                    if (isFullscreen || !isMobile) ...[
                                      GestureDetector(
                                        onTap: () {
                                          BoxFit nextFit;
                                          if (videoFit == BoxFit.contain) {
                                            nextFit = BoxFit.cover;
                                          } else if (videoFit == BoxFit.cover) {
                                            nextFit = BoxFit.fill;
                                          } else {
                                            nextFit = BoxFit.contain;
                                          }
                                          onVideoFitChanged(nextFit);
                                        },
                                        behavior: HitTestBehavior.opaque,
                                        child: Icon(
                                          videoFit == BoxFit.contain
                                              ? Icons.aspect_ratio
                                              : videoFit == BoxFit.cover
                                                  ? Icons.fullscreen
                                                  : Icons.fit_screen,
                                          color: Colors.white,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],

                                    // Quality Selector Button
                                    Theme(
                                      data: Theme.of(context).copyWith(
                                        cardColor: const Color(0xFF1C1917),
                                      ),
                                      child: PopupMenuButton<String>(
                                        initialValue: currentQuality,
                                        tooltip: 'Select Quality',
                                        position: PopupMenuPosition.over,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                          side: const BorderSide(
                                            color: Color(0x3FF59E0B),
                                          ),
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.tune,
                                                color: Color(0xFFF59E0B),
                                                size: 18,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                currentQuality == 'Auto'
                                                    ? 'Auto'
                                                    : currentQuality.contains('p')
                                                        ? currentQuality
                                                        : '${currentQuality}p',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        onSelected: onQualityChanged,
                                        itemBuilder: (BuildContext context) {
                                          return availableQualities.map((String val) {
                                            final isSelected = val == currentQuality;
                                            return PopupMenuItem<String>(
                                              value: val,
                                              height: 36,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    isSelected ? Icons.check_circle : Icons.circle_outlined,
                                                    color: isSelected ? const Color(0xFFF59E0B) : Colors.white38,
                                                    size: 14,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    val,
                                                    style: TextStyle(
                                                      color: isSelected ? const Color(0xFFF59E0B) : Colors.white.withOpacity(0.8),
                                                      fontSize: 12,
                                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }).toList();
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // Picture-in-Picture (PiP) Button
                                    if (onEnterPip != null) ...[
                                      GestureDetector(
                                        onTap: onEnterPip,
                                        behavior: HitTestBehavior.opaque,
                                        child: const Icon(
                                          Icons.picture_in_picture_alt_rounded,
                                          color: Color(0xFFF59E0B),
                                          size: 21,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],

                                    // Fullscreen Toggle Button
                                    GestureDetector(
                                      onTap: onFullscreenToggle,
                                      behavior: HitTestBehavior.opaque,
                                      child: Icon(
                                        isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // EPG Live Program display
                if (epgText != null && epgText!.isNotEmpty)
                  Positioned(
                    left: 14 + MediaQuery.of(context).padding.left,
                    bottom: reelsMode
                        ? 160.0 + MediaQuery.of(context).padding.bottom
                        : (isMobile && !isFullscreen)
                            ? 42.0
                            : 54.0 + MediaQuery.of(context).padding.bottom,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.white24, width: 0.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.schedule, color: Color(0xFFF59E0B), size: 10),
                            const SizedBox(width: 4),
                            Text(
                              epgText!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Reels shortcut button (restored to top right corner)
                if (onEnterReels != null && !reelsMode)
                  Positioned(
                    top: isFullscreen ? 12 + MediaQuery.of(context).padding.top : 8,
                    right: isFullscreen ? 12 + MediaQuery.of(context).padding.right : 8,
                    child: GestureDetector(
                      onTap: onEnterReels,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: const [
                            BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 2)),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.view_carousel, color: Colors.black, size: 14),
                            SizedBox(width: 4),
                            Text(
                              'Reels',
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
