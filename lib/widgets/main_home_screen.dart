import 'dart:async';
import 'package:flutter/material.dart';
import '../models/channel.dart';
import '../models/playlist.dart';
import '../services/playlist_service.dart';
import '../utils/storage.dart';
import '../home_page.dart';

class MainHomeScreen extends StatefulWidget {
  final VoidCallback onOpenLiveTv;
  final Function(Channel channel)? onSelectChannel;
  final Function(String category)? onSelectCategory;

  const MainHomeScreen({
    super.key,
    required this.onOpenLiveTv,
    this.onSelectChannel,
    this.onSelectCategory,
  });

  @override
  State<MainHomeScreen> createState() => _MainHomeScreenState();
}

class _MainHomeScreenState extends State<MainHomeScreen> with SingleTickerProviderStateMixin {
  // Slider Carousel Controller & State
  final PageController _sliderController = PageController(viewportFraction: 0.92);
  int _currentSlideIndex = 0;
  Timer? _autoSliderTimer;

  // Channels data loaded from PlaylistService
  List<Channel> _featuredChannels = [];
  List<Channel> _recentChannels = [];
  bool _isLoadingData = true;

  // Animation controller for Live TV button pulse
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  final List<Map<String, String>> _sliderBanners = [
    {
      'tag': '🔴 LIVE MATCH',
      'title': 'T20 & IPL Sports Live',
      'subtitle': 'HD 60FPS Ultra Low Latency Stream',
      'buttonText': 'Watch Sports Live',
      'gradient': 'sports',
    },
    {
      'tag': '⚡ TOP NEWS 24/7',
      'title': 'Somoy & Jamuna News Live',
      'subtitle': 'Breaking Bangla & World News Updates',
      'buttonText': 'Watch Live News',
      'gradient': 'news',
    },
    {
      'tag': '🔥 POPULAR DRAMA',
      'title': 'Bangla Movies & Cinema',
      'subtitle': 'Non-Stop HD Entertainment Channels',
      'buttonText': 'Watch Entertainment',
      'gradient': 'entertainment',
    },
    {
      'tag': '🛡️ MULTI-SERVER',
      'title': 'Smart Backup Failover',
      'subtitle': 'Automatic Server Mirror Switching',
      'buttonText': 'Explore All Channels',
      'gradient': 'tech',
    },
  ];

  @override
  void initState() {
    super.initState();

    // Pulse animation for Live TV button
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Start auto slide timer for content carousel
    _autoSliderTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!mounted || !_sliderController.hasClients) return;
      int nextIndex = (_currentSlideIndex + 1) % _sliderBanners.length;
      _sliderController.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });

    _loadChannelsData();
  }

  @override
  void dispose() {
    _autoSliderTimer?.cancel();
    _sliderController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _loadChannelsData() async {
    final playlists = PlaylistService.getBuiltInPlaylists();
    if (playlists.isNotEmpty) {
      final data = await PlaylistService.fetchPlaylist(playlists.first);
      final allCh = <Channel>[];
      final seenKeys = <String>{};
      data.forEach((cat, chList) {
        for (var ch in chList) {
          final key = ch.urls.isNotEmpty ? ch.urls.first : ch.name;
          if (!ch.isAPK && !seenKeys.contains(key)) {
            seenKeys.add(key);
            allCh.add(ch);
          }
        }
      });

      if (mounted) {
        setState(() {
          _featuredChannels = allCh.take(12).toList();
          _recentChannels = AppStorage.getRecentWatched();
          _isLoadingData = false;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoadingData = false;
        });
      }
    }
  }

  LinearGradient _getBannerGradient(String type) {
    switch (type) {
      case 'sports':
        return const LinearGradient(
          colors: [Color(0xFF4C1D95), Color(0xFFB91C1C), Color(0xFF1E1B4B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'news':
        return const LinearGradient(
          colors: [Color(0xFF065F46), Color(0xFFD97706), Color(0xFF064E3B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'entertainment':
        return const LinearGradient(
          colors: [Color(0xFF831843), Color(0xFFC026D3), Color(0xFF4C1D95)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'tech':
      default:
        return const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF0F172A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isWide = media.size.width > 768;

    return Scaffold(
      backgroundColor: const Color(0xFF0C0A09),
      body: SafeArea(
        top: true,
        bottom: true,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // --- 1. Top App Header Bar ---
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: const BoxDecoration(
                  color: Color(0xFF0C0A09),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // App Logo & Name
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFF59E0B).withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: ClipOval(
                            child: Image.asset(
                              'assets/ico.png',
                              width: 34,
                              height: 34,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'GENOIN',
                                  style: TextStyle(
                                    fontStyle: FontStyle.italic,
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'HDTV',
                                  style: TextStyle(
                                    fontStyle: FontStyle.italic,
                                    color: Color(0xFFF59E0B),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'Live TV & Streaming',
                              style: TextStyle(
                                color: Colors.white38,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    // Right Live Badge & Quick TV Button
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFEF4444).withOpacity(0.4),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 8,
                                color: Color(0xFFEF4444),
                              ),
                              SizedBox(width: 5),
                              Text(
                                'LIVE',
                                style: TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton(
                          onPressed: widget.onOpenLiveTv,
                          icon: const Icon(
                            Icons.tv_rounded,
                            color: Color(0xFFF59E0B),
                            size: 24,
                          ),
                          tooltip: 'Open Live TV',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // --- 2. Content Slider Image Carousel ---
            SliverToBoxAdapter(
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  SizedBox(
                    height: isWide ? 220 : 170,
                    child: PageView.builder(
                      controller: _sliderController,
                      onPageChanged: (index) {
                        setState(() {
                          _currentSlideIndex = index;
                        });
                      },
                      itemCount: _sliderBanners.length,
                      itemBuilder: (context, index) {
                        final item = _sliderBanners[index];
                        return AnimatedBuilder(
                          animation: _sliderController,
                          builder: (context, child) {
                            double value = 1.0;
                            if (_sliderController.position.haveDimensions) {
                              value = (_sliderController.page! - index);
                              value = (1 - (value.abs() * 0.1)).clamp(0.9, 1.0);
                            }
                            return Transform.scale(
                              scale: value,
                              child: child,
                            );
                          },
                          child: GestureDetector(
                            onTap: widget.onOpenLiveTv,
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                gradient: _getBannerGradient(item['gradient']!),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.4),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Stack(
                                children: [
                                  // Background accent circle design
                                  Positioned(
                                    right: -20,
                                    bottom: -20,
                                    child: Container(
                                      width: 140,
                                      height: 140,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white.withOpacity(0.06),
                                      ),
                                    ),
                                  ),

                                  // Content Info Overlay
                                  Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        // Tag Pill
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.35),
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(
                                              color: Colors.white.withOpacity(0.2),
                                            ),
                                          ),
                                          child: Text(
                                            item['tag']!,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),

                                        // Title & Subtitle
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item['title']!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: isWide ? 20 : 16,
                                                fontWeight: FontWeight.bold,
                                                fontFamily: 'Poppins',
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              item['subtitle']!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: Colors.white.withOpacity(0.8),
                                                fontSize: isWide ? 13 : 11.5,
                                              ),
                                            ),
                                          ],
                                        ),

                                        // Action Button
                                        Align(
                                          alignment: Alignment.bottomRight,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF59E0B),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  item['buttonText']!,
                                                  style: const TextStyle(
                                                    color: Colors.black,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                const Icon(
                                                  Icons.arrow_forward_rounded,
                                                  size: 13,
                                                  color: Colors.black,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // Carousel Page Indicator Dots
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_sliderBanners.length, (index) {
                      final isSelected = _currentSlideIndex == index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: isSelected ? 20 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isSelected ? const Color(0xFFF59E0B) : Colors.white24,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),

            // --- 3. LIVE TV FEATURED BANNER SECTION ---
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📺 LIVE TV BROADCAST',
                      style: TextStyle(
                        color: Color(0xFFF59E0B),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Main Live TV Banner Card
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF1C1917),
                            Color(0xFF292524),
                            Color(0xFF1C1917),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withOpacity(0.3),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFF59E0B).withOpacity(0.12),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          // Background TV Icon Glow
                          Positioned(
                            right: -10,
                            top: -10,
                            child: Icon(
                              Icons.live_tv_rounded,
                              size: 130,
                              color: Colors.white.withOpacity(0.04),
                            ),
                          ),

                          Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEF4444),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.play_arrow_rounded,
                                            color: Colors.white,
                                            size: 14,
                                          ),
                                          SizedBox(width: 2),
                                          Text(
                                            'LIVE NOW',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '100+ HD Channels Available',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.6),
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Watch Live TV Channels',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Stream Sports, News, Bangla & International TV with instant multi-server backup failover.',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.75),
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 20),

                                // Prominent "Click to see Live" Button
                                ScaleTransition(
                                  scale: _pulseAnimation,
                                  child: Container(
                                    width: double.infinity,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFF59E0B),
                                          Color(0xFFD97706),
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFFF59E0B).withOpacity(0.4),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: widget.onOpenLiveTv,
                                        borderRadius: BorderRadius.circular(12),
                                        child: const Center(
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.play_circle_fill_rounded,
                                                color: Colors.black,
                                                size: 24,
                                              ),
                                              SizedBox(width: 8),
                                              Text(
                                                'Click to See Live TV',
                                                style: TextStyle(
                                                  color: Colors.black,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w900,
                                                  fontFamily: 'Poppins',
                                                  letterSpacing: 0.3,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // --- 4. QUICK CATEGORIES SHORTCUTS ---
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(
                      '⚡ Quick Categories',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        _buildCategoryChip('📺 All Channels', Icons.tv_rounded),
                        _buildCategoryChip('🇧🇩 Bangla', Icons.flag_rounded),
                        _buildCategoryChip('⚽ Sports', Icons.sports_soccer_rounded),
                        _buildCategoryChip('📰 News', Icons.newspaper_rounded),
                        _buildCategoryChip('🎭 Entertainment', Icons.movie_rounded),
                        _buildCategoryChip('⭐ Favorites', Icons.star_rounded),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // --- 5. FEATURED LIVE CHANNELS GRID ---
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '🔥 Featured Channels',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    TextButton(
                      onPressed: widget.onOpenLiveTv,
                      child: const Row(
                        children: [
                          Text(
                            'View All',
                            style: TextStyle(
                              color: Color(0xFFF59E0B),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: Color(0xFFF59E0B),
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_isLoadingData)
              const SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B)),
                    ),
                  ),
                ),
              )
            else if (_featuredChannels.isEmpty)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1917),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Tap Live TV to fetch playlist and watch channels.',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: widget.onOpenLiveTv,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF59E0B),
                        ),
                        child: const Text('Open TV', style: TextStyle(color: Colors.black, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isWide ? 4 : 2,
                    childAspectRatio: 2.3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final ch = _featuredChannels[index];
                      return GestureDetector(
                        onTap: () {
                          if (widget.onSelectChannel != null) {
                            widget.onSelectChannel!(ch);
                          } else {
                            widget.onOpenLiveTv();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1C1917),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.08),
                            ),
                          ),
                          child: Row(
                            children: [
                              // Channel Logo
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: ch.logo.isNotEmpty
                                    ? Image.network(
                                        ch.logo,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => const Center(
                                          child: Icon(Icons.tv_rounded, color: Colors.white38, size: 18),
                                        ),
                                      )
                                    : const Center(
                                        child: Icon(Icons.tv_rounded, color: Colors.white38, size: 18),
                                      ),
                              ),
                              const SizedBox(width: 8),
                              // Title & Tag
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ch.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      ch.category,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.45),
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.play_arrow_rounded,
                                color: Color(0xFFF59E0B),
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    childCount: _featuredChannels.length,
                  ),
                ),
              ),

            // --- 6. APP FEATURES HIGHLIGHTS ---
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 28, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '✨ Features & Highlights',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildFeatureCard(
                            Icons.dns_rounded,
                            'Auto Server Backup',
                            'Instant failover when a mirror drops',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildFeatureCard(
                            Icons.schedule_rounded,
                            'Live EPG Guide',
                            'See active program schedule',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildFeatureCard(
                            Icons.view_carousel_rounded,
                            'Shorts Reels TV',
                            'Swipe up/down like TikTok/Reels',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildFeatureCard(
                            Icons.high_quality_rounded,
                            'Multi Quality HLS',
                            'Auto 1080p, 720p, 480p streams',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Footer
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 24),
                alignment: Alignment.center,
                child: Column(
                  children: [
                    Text(
                      'GENOIN HDTV • Unlimited Live TV Experience',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.35),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Developed by: Saidur Rahman Bhuiyan',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.25),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String label, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () {
          if (widget.onSelectCategory != null) {
            widget.onSelectCategory!(label);
          } else {
            widget.onOpenLiveTv();
          }
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1917),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withOpacity(0.12),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: const Color(0xFFF59E0B), size: 14),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureCard(IconData icon, String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1917),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withOpacity(0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFFF59E0B), size: 20),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
