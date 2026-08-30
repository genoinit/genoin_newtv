import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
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

  // Search State
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Playlist / Server Selection State
  final List<Playlist> _playlists = PlaylistService.getBuiltInPlaylists();
  late Playlist _selectedPlaylist;

  // Category Filter State
  String _activeCategoryFilter = '📺 All Channels';

  // Channels data loaded from PlaylistService
  List<Channel> _allChannels = [];
  List<Channel> _favoriteChannels = [];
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
    _selectedPlaylist = _playlists.isNotEmpty ? _playlists.first : Playlist(name: 'Genoin', type: 'm3u');

    // Pulse animation for Live TV button
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.04).animate(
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

    _loadPlaylistData(_selectedPlaylist);
  }

  @override
  void dispose() {
    _autoSliderTimer?.cancel();
    _sliderController.dispose();
    _pulseController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPlaylistData(Playlist playlist) async {
    setState(() {
      _selectedPlaylist = playlist;
      _isLoadingData = true;
    });

    final data = await PlaylistService.fetchPlaylist(playlist);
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

    final favNames = AppStorage.getFavorites();
    final favList = allCh.where((c) => favNames.contains(c.name)).toList();

    if (mounted) {
      setState(() {
        _allChannels = allCh;
        _favoriteChannels = favList;
        _recentChannels = AppStorage.getRecentWatched();
        _isLoadingData = false;
      });
    }
  }

  List<Channel> get _filteredChannels {
    List<Channel> base = _allChannels;

    if (_activeCategoryFilter == '⭐ Favorites') {
      base = _favoriteChannels;
    } else if (_activeCategoryFilter == '🇧🇩 Bangla') {
      base = base.where((c) => c.category.toLowerCase().contains('bangla') || c.name.toLowerCase().contains('bangla') || c.category.contains('BD')).toList();
    } else if (_activeCategoryFilter == '⚽ Sports') {
      base = base.where((c) => c.category.toLowerCase().contains('sport') || c.name.toLowerCase().contains('sport') || c.category.toLowerCase().contains('cricket') || c.category.toLowerCase().contains('t20')).toList();
    } else if (_activeCategoryFilter == '📰 News') {
      base = base.where((c) => c.category.toLowerCase().contains('news') || c.name.toLowerCase().contains('news')).toList();
    } else if (_activeCategoryFilter == '🎭 Entertainment') {
      base = base.where((c) => c.category.toLowerCase().contains('ent') || c.category.toLowerCase().contains('movie') || c.category.toLowerCase().contains('drama') || c.name.toLowerCase().contains('cinema')).toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      base = base.where((c) => c.name.toLowerCase().contains(q) || c.category.toLowerCase().contains(q)).toList();
    }

    return base;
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

  void _showEPGScheduleModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1917),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        final List<Map<String, String>> schedule = [
          {'time': 'NOW', 'channel': 'T Sports', 'title': 'IPL Live Broadcast 2026', 'status': 'LIVE'},
          {'time': '08:00 PM', 'channel': 'Somoy TV', 'title': 'Prime News Bulletin', 'status': 'UPCOMING'},
          {'time': '09:15 PM', 'channel': 'Jamuna TV', 'title': 'Investigative Talk Show', 'status': 'UPCOMING'},
          {'time': '10:00 PM', 'channel': 'Geo Bangla', 'title': 'Mega Drama Serial HD', 'status': 'UPCOMING'},
          {'time': '11:30 PM', 'channel': 'Independent', 'title': 'Late Night World Report', 'status': 'UPCOMING'},
        ];

        return Container(
          padding: const EdgeInsets.all(16),
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.schedule_rounded, color: Color(0xFFF59E0B), size: 20),
                      SizedBox(width: 8),
                      Text(
                        '📅 Today EPG Schedule',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white60, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Divider(color: Colors.white.withOpacity(0.1)),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: schedule.length,
                  itemBuilder: (context, index) {
                    final item = schedule[index];
                    final isLive = item['status'] == 'LIVE';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isLive ? const Color(0xFFF59E0B).withOpacity(0.12) : Colors.black26,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isLive ? const Color(0xFFF59E0B).withOpacity(0.4) : Colors.white10,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: isLive ? const Color(0xFFEF4444) : Colors.white12,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              item['time']!,
                              style: TextStyle(
                                color: isLive ? Colors.white : Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item['title']!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  item['channel']!,
                                  style: const TextStyle(
                                    color: Color(0xFFF59E0B),
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              widget.onOpenLiveTv();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF59E0B),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Watch', style: TextStyle(color: Colors.black, fontSize: 10.5, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _getServerIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('bangla')) return Icons.flag_rounded;
    if (n.contains('sport')) return Icons.sports_soccer_rounded;
    if (n.contains('ftp')) return Icons.folder_zip_rounded;
    return Icons.dns_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isWide = media.size.width > 768;
    final displayedList = _filteredChannels;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldExit = await _showExitConfirmation(context);
        if (shouldExit == true) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0C0A09),
        body: SafeArea(
          top: true,
          bottom: false,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // --- 1. Compact Top App Header Bar ---
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: const BoxDecoration(
                    color: Color(0xFF0C0A09),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFF59E0B).withOpacity(0.3),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: ClipOval(
                              child: Image.asset(
                                'assets/ico.png',
                                width: 28,
                                height: 28,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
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
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                      fontFamily: 'Poppins',
                                    ),
                                  ),
                                  SizedBox(width: 3),
                                  Text(
                                    'HDTV',
                                    style: TextStyle(
                                      fontStyle: FontStyle.italic,
                                      color: Color(0xFFF59E0B),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                'Live TV & Streaming',
                                style: TextStyle(
                                  color: Colors.white38,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      Row(
                        children: [
                          IconButton(
                            onPressed: () => _showEPGScheduleModal(context),
                            padding: const EdgeInsets.all(4),
                            constraints: const BoxConstraints(),
                            icon: const Icon(
                              Icons.calendar_month_rounded,
                              color: Colors.white70,
                              size: 20,
                            ),
                            tooltip: 'Today EPG Schedule',
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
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
                                  size: 6,
                                  color: Color(0xFFEF4444),
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'LIVE',
                                  style: TextStyle(
                                    color: Color(0xFFEF4444),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: widget.onOpenLiveTv,
                            padding: const EdgeInsets.all(4),
                            constraints: const BoxConstraints(),
                            icon: const Icon(
                              Icons.tv_rounded,
                              color: Color(0xFFF59E0B),
                              size: 22,
                            ),
                            tooltip: 'Open Live TV',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // --- 2. Compact Server Playlist Selector ---
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 32,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: _playlists.length,
                            itemBuilder: (context, index) {
                              final pl = _playlists[index];
                              final isSelected = pl.name == _selectedPlaylist.name;
                              return GestureDetector(
                                onTap: () => _loadPlaylistData(pl),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isSelected ? const Color(0xFFF59E0B) : const Color(0xFF1C1917),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isSelected ? const Color(0xFFF59E0B) : Colors.white.withOpacity(0.1),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _getServerIcon(pl.name),
                                        size: 13,
                                        color: isSelected ? Colors.black : Colors.white70,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        pl.name,
                                        style: TextStyle(
                                          color: isSelected ? Colors.black : Colors.white,
                                          fontSize: 11,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // --- 3. Compact Search Bar ---
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1917),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _searchQuery.isNotEmpty ? const Color(0xFFF59E0B) : Colors.white.withOpacity(0.12),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: Color(0xFFF59E0B), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style: const TextStyle(color: Colors.white, fontSize: 12.5),
                          decoration: const InputDecoration(
                            hintText: 'Search channels...',
                            hintStyle: TextStyle(color: Colors.white38, fontSize: 11.5),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: (val) {
                            setState(() {
                              _searchQuery = val;
                            });
                          },
                        ),
                      ),
                      if (_searchQuery.isNotEmpty) ...[
                        Text(
                          '${displayedList.length}',
                          style: const TextStyle(
                            color: Color(0xFFF59E0B),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                            });
                          },
                          child: const Icon(Icons.cancel_rounded, color: Colors.white60, size: 16),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // --- 4. Minimized Content Slider Carousel ---
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    SizedBox(
                      height: isWide ? 170 : 120,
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
                          return GestureDetector(
                            onTap: widget.onOpenLiveTv,
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: _getBannerGradient(item['gradient']!),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.35),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            item['tag']!,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF59E0B),
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                item['buttonText']!,
                                                style: const TextStyle(
                                                  color: Colors.black,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(width: 2),
                                              const Icon(Icons.arrow_forward_rounded, size: 11, color: Colors.black),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['title']!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: isWide ? 16 : 13.5,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'Poppins',
                                          ),
                                        ),
                                        Text(
                                          item['subtitle']!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white.withOpacity(0.8),
                                            fontSize: isWide ? 11.5 : 10,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_sliderBanners.length, (index) {
                        final isSelected = _currentSlideIndex == index;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 2.5),
                          width: isSelected ? 14 : 5,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFFF59E0B) : Colors.white24,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),

              // --- 5. STREAMLINED LIVE TV MAIN BANNER ---
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1C1917), Color(0xFF292524)],
                      ),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withOpacity(0.3),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'LIVE NOW',
                                      style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${_allChannels.length} HD Channels Active',
                                    style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 10.5),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Watch Live TV Broadcasts',
                                style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins'),
                              ),
                            ],
                          ),
                        ),
                        ScaleTransition(
                          scale: _pulseAnimation,
                          child: ElevatedButton(
                            onPressed: widget.onOpenLiveTv,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF59E0B),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.play_circle_fill_rounded, color: Colors.black, size: 16),
                                SizedBox(width: 4),
                                Text('Watch Live', style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w900)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // --- 6. ⭐ QUICK FAVORITES BAR (IF FAVORITES EXIST) ---
              if (_favoriteChannels.isNotEmpty)
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                        child: Text(
                          '⭐ Your Favorites',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins'),
                        ),
                      ),
                      SizedBox(
                        height: 40,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          itemCount: _favoriteChannels.length,
                          itemBuilder: (context, index) {
                            final ch = _favoriteChannels[index];
                            return GestureDetector(
                              onTap: () {
                                if (widget.onSelectChannel != null) {
                                  widget.onSelectChannel!(ch);
                                } else {
                                  widget.onOpenLiveTv();
                                }
                              },
                              child: Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1C1917),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.3)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 13),
                                    const SizedBox(width: 4),
                                    Text(ch.name, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),

              // --- 7. QUICK CATEGORIES SHORTCUTS ---
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      child: Text(
                        '⚡ Quick Categories',
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins'),
                      ),
                    ),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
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

              // --- 8. COMPACT POPULAR CHANNELS GRID & SEARCH RESULTS ---
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _searchQuery.isNotEmpty ? '🔍 Search Results (${displayedList.length})' : '🔥 Popular Channels (${displayedList.length})',
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins'),
                      ),
                      GestureDetector(
                        onTap: () {
                          if (widget.onSelectCategory != null) {
                            widget.onSelectCategory!(_activeCategoryFilter);
                          } else {
                            widget.onOpenLiveTv();
                          }
                        },
                        child: const Row(
                          children: [
                            Text('View All', style: TextStyle(color: Color(0xFFF59E0B), fontSize: 11, fontWeight: FontWeight.bold)),
                            Icon(Icons.chevron_right_rounded, color: Color(0xFFF59E0B), size: 14),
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
                      padding: EdgeInsets.all(16.0),
                      child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B))),
                    ),
                  ),
                )
              else if (displayedList.isEmpty)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFF1C1917), borderRadius: BorderRadius.circular(10)),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Color(0xFFF59E0B), size: 18),
                        const SizedBox(width: 8),
                        const Expanded(child: Text('No matching channels found.', style: TextStyle(color: Colors.white70, fontSize: 11.5))),
                        ElevatedButton(
                          onPressed: widget.onOpenLiveTv,
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
                          child: const Text('Open TV', style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: isWide ? 4 : 2,
                      childAspectRatio: isWide ? 3.4 : 2.8,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final ch = displayedList[index];
                        return GestureDetector(
                          onTap: () {
                            if (widget.onSelectChannel != null) {
                              widget.onSelectChannel!(ch);
                            } else {
                              widget.onOpenLiveTv();
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1C1917),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white.withOpacity(0.08)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(5)),
                                  clipBehavior: Clip.antiAlias,
                                  child: ch.logo.isNotEmpty
                                      ? Image.network(
                                          ch.logo,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.tv_rounded, color: Colors.white38, size: 14)),
                                        )
                                      : const Center(child: Icon(Icons.tv_rounded, color: Colors.white38, size: 14)),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(ch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                                      Text(ch.category, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 9)),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.play_arrow_rounded, color: Color(0xFFF59E0B), size: 15),
                              ],
                            ),
                          ),
                        );
                      },
                      childCount: displayedList.length,
                    ),
                  ),
                ),

              // --- 9. COMPACT APP FEATURES HIGHLIGHTS ---
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(14, 16, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('✨ Features & Highlights', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins')),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _buildFeatureCard(Icons.dns_rounded, 'Auto Server Backup', 'Instant failover on drop')),
                          const SizedBox(width: 6),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _showEPGScheduleModal(context),
                              child: _buildFeatureCard(Icons.schedule_rounded, 'Live EPG Guide', 'Active show schedule'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(child: _buildFeatureCard(Icons.view_carousel_rounded, 'Shorts Reels TV', 'Swipe up/down TV Reels')),
                          const SizedBox(width: 6),
                          Expanded(child: _buildFeatureCard(Icons.high_quality_rounded, 'Multi Quality HLS', 'Auto 1080p, 720p streams')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Footer
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  alignment: Alignment.center,
                  child: Column(
                    children: [
                      Text('GENOIN HDTV • Unlimited Live TV Experience', style: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 10, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Text('Developed by: Saidur Rahman Bhuiyan', style: TextStyle(color: Colors.white.withOpacity(0.25), fontSize: 9)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String label, IconData icon) {
    final isSelected = _activeCategoryFilter == label;
    return Container(
      margin: const EdgeInsets.only(right: 5),
      child: InkWell(
        onTap: () {
          setState(() {
            _activeCategoryFilter = label;
          });
          if (widget.onSelectCategory != null) {
            widget.onSelectCategory!(label);
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFF59E0B) : const Color(0xFF1C1917),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isSelected ? const Color(0xFFF59E0B) : Colors.white.withOpacity(0.1)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: isSelected ? Colors.black : const Color(0xFFF59E0B), size: 12),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(color: isSelected ? Colors.black : Colors.white, fontSize: 11, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureCard(IconData icon, String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1917),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFFF59E0B), size: 16),
          const SizedBox(height: 4),
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
          Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 9)),
        ],
      ),
    );
  }

  Future<bool?> _showExitConfirmation(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1917),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        title: const Text('Exit Application', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Are you sure you want to close GENOIN HDTV?', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13)),
            const SizedBox(height: 16),
            Divider(color: Colors.white.withOpacity(0.1), height: 1),
            const SizedBox(height: 10),
            Text('DEVELOPER INFO', style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 9.5, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
            const SizedBox(height: 6),
            const Text('Saidur Rahman Bhuiyan', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(
              children: [
                _buildSocialButton(icon: Icons.facebook, url: 'https://facebook.com/thesaidursumon', tooltip: 'Facebook'),
                const SizedBox(width: 8),
                _buildSocialButton(icon: Icons.send, url: 'https://t.me/thesaidursumon', tooltip: 'Telegram'),
                const SizedBox(width: 8),
                _buildSocialButton(icon: Icons.chat, url: 'https://wa.me/8801891965724', tooltip: 'WhatsApp'),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text('Cancel', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13))),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(backgroundColor: const Color(0xFFEF4444).withOpacity(0.15), foregroundColor: const Color(0xFFEF4444), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6)),
            child: const Text('Exit', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildSocialButton({required IconData icon, required String url, required String tooltip}) {
    return IconButton(
      onPressed: () => _launchURL(url),
      tooltip: tooltip,
      style: IconButton.styleFrom(backgroundColor: Colors.white.withOpacity(0.06), padding: const EdgeInsets.all(6), minimumSize: const Size(32, 32)),
      icon: Icon(icon, size: 16, color: const Color(0xFFF59E0B)),
    );
  }

  Future<void> _launchURL(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }
}
