import '../widgets/home_game_controls.dart';
import '../widgets/responsive_catalog_grid.dart';
// lib/pages/games_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../state.dart';
import '../api_room.dart';
// لو حبيتي تستخدمين القواعد لاحقًا
import '../widgets/room_timer_banner.dart';
import '../widgets/app_snackbar.dart';
import 'match_page.dart';
import 'scan_page.dart';
import 'package:geolocator/geolocator.dart';

// ربط كل لعبة بأيقونتها (SVG) داخل أزرار الألعاب.
// NOTE: هذه الخريطة قابلة للتعديل لاحقًا إذا أردتِ تبديل أيقونة لعبة معيّنة.
const Map<String, String> _gamePngAssetById = <String, String>{
  'قدم': 'lib/assets/games_png/games-01.png',
  'طائره': 'lib/assets/games_png/games-02.png',
  'سله': 'lib/assets/games_png/games-03.png',
  'دفان': 'lib/assets/games_png/games-26.png',
  'تنس ارضي': 'lib/assets/games_png/games-05.png',
  'بيبيفوت': 'lib/assets/games_png/games-06.png',
  'بادل': 'lib/assets/games_png/games-07.png',
  'بلوت': 'lib/assets/games_png/games-24.png',
  'هند': 'lib/assets/games_png/games-09.png',
  'كوت': 'lib/assets/games_png/games-08.png',
  'سبيتة': 'lib/assets/games_png/games-25.png',
  'بولنج': 'lib/assets/games_png/games-16.png',
  'بلياردو': 'lib/assets/games_png/games-15.png',
  'تنس طاولة': 'lib/assets/games_png/games-17.png',
  'شطرنج': 'lib/assets/games_png/games-18.png',
  'تريكس': 'lib/assets/games_png/games-11.png',
  'دامه': 'lib/assets/games_png/games-19.png',
  'كيرم': 'lib/assets/games_png/games-20.png',
  'دومنه': 'lib/assets/games_png/games-21.png',
  'طاوله': 'lib/assets/games_png/games-22.png',
  'اونو': 'lib/assets/games_png/games-13.png',
  'جاكارو': 'lib/assets/games_png/games-23.png',
};

const Map<String, String> _gameSvgAssetById = <String, String>{
  'قدم': 'lib/assets/games_svg/games-01.svg',
  'طائره': 'lib/assets/games_svg/games-02.svg',
  'سله': 'lib/assets/games_svg/games-03.svg',
  'دفان': 'lib/assets/games_svg/games-26.svg',
  'تنس ارضي': 'lib/assets/games_svg/games-05.svg',
  'بيبيفوت': 'lib/assets/games_svg/games-06.svg',
  'بادل': 'lib/assets/games_svg/games-07.svg',
  'بلوت': 'lib/assets/games_svg/games-24.svg',
  'هند': 'lib/assets/games_svg/games-09.svg',
  'كوت': 'lib/assets/games_svg/games-08.svg',
  'سبيتة': 'lib/assets/games_svg/games-25.svg',
  'بولنج': 'lib/assets/games_svg/games-16.svg',
  'بلياردو': 'lib/assets/games_svg/games-15.svg',
  'تنس طاولة': 'lib/assets/games_svg/games-17.svg',
  'شطرنج': 'lib/assets/games_svg/games-18.svg',
  'تريكس': 'lib/assets/games_svg/games-11.svg',
  'دامه': 'lib/assets/games_svg/games-19.svg',
  'كيرم': 'lib/assets/games_svg/games-20.svg',
  'دومنه': 'lib/assets/games_svg/games-21.svg',
  'طاوله': 'lib/assets/games_svg/games-22.svg',
  'اونو': 'lib/assets/games_svg/games-13.svg',
  'جاكارو': 'lib/assets/games_svg/games-23.svg',
};

const Map<String, String> _categoryDisplayArabic = <String, String>{
  'رياضة': 'رياضة',
  'ألعاب شعبية': 'ألعاب شعبية',
  'جنجفة': 'جنجفة',
};

class GamesPage extends StatefulWidget {
  final AppState app;
  final bool embedded;
  const GamesPage({super.key, required this.app, this.embedded = false});

  @override
  State<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends State<GamesPage> {
  AppState get app => widget.app;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // إذا ما في اختيار سابق، نختار أول كاتيجوري
      if (app.selectedCategory == null && app.mainGames.isNotEmpty) {
        app.setSelectedGame(null, category: app.mainGames.keys.first);
      }
      // لو في Game محفوظة، نخليه، وإلا نختار أول لعبة في الكاتيجوري
      if (app.selectedGame == null &&
          app.selectedCategory != null &&
          app.mainGames[app.selectedCategory] != null &&
          app.mainGames[app.selectedCategory]!.isNotEmpty) {
        final g = app.mainGames[app.selectedCategory]!.first;
        app.setSelectedGame(g, category: app.selectedCategory);
      }
    });

    // لو في روم قديم بعد الحسم، نتأكد من حالته ونمسحه لو منتهي
    Future.microtask(_checkCurrentRoomStatus);
  }

  void _msg(String text, {bool error = false, bool success = false}) {
    showAppSnack(context, text, error: error, success: success);
  }

  String? get _selectedCategory => app.selectedCategory;
  String? get _selectedGame => app.selectedGame;

  String? _pngForGame(String gameId) {
    final id = gameId.trim();
    return _gamePngAssetById[id];
  }

  String? _svgForGame(String gameId) => _gameSvgAssetById[gameId.trim()];

  String _categoryDisplayLabel(String categoryId) {
    final label = app.categoryLabel(categoryId);
    if (app.isEnglish) return label;
    return _categoryDisplayArabic[label] ??
        _categoryDisplayArabic[categoryId] ??
        label;
  }

  bool _isRoomNotFoundError(Object e) {
    final s = e.toString();
    return s.contains('ROOM_NOT_FOUND') || s.contains('HTTP 404');
  }

  Future<void> _resumeActiveRoom(String code, {String? expectedGameId}) async {
    if (code.trim().isEmpty) return;
    try {
      final room = await ApiRoom.getRoomByCode(
        code,
        token: app.token,
      );
      final status = room['status']?.toString();
      if (status != null && status != 'waiting' && status != 'running') {
        app.setRoomCode(null);
        if (mounted) {
          setState(() {});
          _msg('القيم السابق انتهى');
        }
        return;
      }
      final roomGame = (room['gameId'] ?? '').toString().trim();
      final wantedGame = expectedGameId?.trim() ?? '';
      if (wantedGame.isNotEmpty &&
          roomGame.isNotEmpty &&
          roomGame != wantedGame) {
        if (!mounted) return;
        _msg(
          'عندك قيم شغال للعبة ${app.gameLabel(roomGame)}. لغيه أول قبل ما تبدين ${app.gameLabel(wantedGame)}.',
        );
        return;
      }
      if (roomGame.isNotEmpty) {
        app.setSelectedGame(roomGame, category: _selectedCategory);
      }
      if (!mounted) return;
      _msg('رجعناك للقيم الحالي ($code)', success: true);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MatchPage(
            app: app,
            room: room,
          ),
        ),
      );
      if (mounted) setState(() {});
    } catch (e) {
      if (_isRoomNotFoundError(e)) {
        app.setRoomCode(null);
      }
      if (!mounted) return;
      _msg('عندك قيم شغال، بس تعذر فتحه: ${ApiRoom.friendlyError(e)}',
          error: true);
    }
  }

  // ------------ Actions: Create / Join ------------
  Future<void> _checkCurrentRoomStatus() async {
    final code = app.roomCode;
    if (code == null || code.isEmpty) return;
    try {
      final room = await ApiRoom.getRoomByCode(
        code,
        token: app.token,
      );
      final status = room['status']?.toString();
      if (status != null && status != 'waiting' && status != 'running') {
        app.setRoomCode(null);
        if (mounted) {
          setState(() {});
          _msg('الروم السابق انتهى');
        }
      }
    } catch (_) {
      // لا نمسح كود الروم على أخطاء اتصال مؤقتة؛ نحتفظ به حتى نتحقق فعليًا أنه انتهى.
      // المسح يتم فقط إذا رجع السيرفر أن الروم غير موجود.
      if (mounted) setState(() {});
    }
  }

  Future<void> _createRoomForSelectedGame() async {
    if (!app.isSignedIn) {
      _msg('سجّل الدخول أولًا');
      return;
    }
    final proceed = await _ensureRulesPrompt();
    if (!proceed) return;
    final game = _selectedGame;
    if (game == null || game.isEmpty) {
      _msg('اختَر اللعبة أولًا');
      return;
    }
    if (app.token == null || app.token!.isEmpty) {
      _msg('التوكن غير موجود — سجّل دخول مرة ثانية');
      return;
    }

    try {
      final pos = await _getLocation();
      final room = await ApiRoom.createRoom(
        gameId: game,
        token: app.token,
        lat: pos?.latitude,
        lng: pos?.longitude,
      );
      final roomGame = (room['gameId'] ?? '').toString().trim();
      if (roomGame.isNotEmpty && roomGame != game) {
        final roomCode = room['code']?.toString().trim();
        if (roomCode != null && roomCode.isNotEmpty) {
          app.setRoomCode(roomCode);
        }
        if (!mounted) return;
        _msg(
          'رجع السيرفر قيم ${app.gameLabel(roomGame)} بدل ${app.gameLabel(game)}. افتحي القيم الحالي أو حدّثي السيرفر.',
        );
        return;
      }
      final code = room['code']?.toString();
      app.setRoomCode(code);

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MatchPage(
            app: app,
            room: room,
          ),
        ),
      );
      setState(() {});
    } catch (e) {
      final active =
          RegExp(r'PLAYER_ALREADY_IN_ACTIVE_ROOM:([A-Z0-9]+)').firstMatch(
        e.toString(),
      );
      if (active != null) {
        final activeCode = active.group(1) ?? '';
        if (activeCode.isNotEmpty) {
          app.setRoomCode(activeCode);
          await _resumeActiveRoom(activeCode, expectedGameId: game);
          return;
        }
      }
      _msg('فشل إنشاء الروم: ${ApiRoom.friendlyError(e)}');
    }
  }

  Future<void> _joinRoomByCode(String code) async {
    if (!app.isSignedIn) {
      _msg('سجّل الدخول أولًا');
      return;
    }
    final proceed = await _ensureRulesPrompt();
    if (!proceed) return;
    if (code.isEmpty) {
      _msg('امسح QR للانضمام');
      return;
    }
    final game = _selectedGame;
    if (game == null || game.isEmpty) {
      _msg('اختَر اللعبة أولًا');
      return;
    }
    if (app.token == null || app.token!.isEmpty) {
      _msg('التوكن غير موجود — سجّل دخول مرة ثانية');
      return;
    }

    try {
      final pos = await _getLocation();
      await ApiRoom.joinByCode(
        code: code,
        token: app.token,
        lat: pos?.latitude,
        lng: pos?.longitude,
      );
      final room = await ApiRoom.getRoomByCode(
        code,
        token: app.token,
      );
      app.setRoomCode(code);

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MatchPage(
            app: app,
            room: room,
          ),
        ),
      );
      setState(() {});
    } catch (e) {
      final active =
          RegExp(r'PLAYER_ALREADY_IN_ACTIVE_ROOM:([A-Z0-9]+)').firstMatch(
        e.toString(),
      );
      if (active != null) {
        final activeCode = active.group(1) ?? '';
        if (activeCode.isNotEmpty) {
          app.setRoomCode(activeCode);
          await _resumeActiveRoom(activeCode, expectedGameId: game);
          return;
        }
      }
      _msg('تعذّر الشّرف: ${ApiRoom.friendlyError(e)}');
    }
  }

  Future<void> _scanAndJoin() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScanPage()),
    );
    if (code == null || code.isEmpty) return;
    await _joinRoomByCode(code.trim());
  }

  Future<void> _openCurrentRoom() async {
    final code = app.roomCode;
    if (code == null || code.isEmpty) {
      _msg('ما عندك روم شغّال حاليًا');
      return;
    }
    final proceed = await _ensureRulesPrompt();
    if (!proceed) return;
    try {
      final room = await ApiRoom.getRoomByCode(
        code,
        token: app.token,
      );
      final status = room['status']?.toString();
      if (status != null && status != 'waiting' && status != 'running') {
        app.setRoomCode(null);
        if (mounted) {
          setState(() {});
          _msg('الروم انتهى، افتح روم جديد');
        }
        return;
      }
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MatchPage(
            app: app,
            room: room,
          ),
        ),
      );
      setState(() {});
    } catch (e) {
      if (_isRoomNotFoundError(e)) {
        app.setRoomCode(null);
      }
      _msg('فشل فتح الروم الحالي: ${ApiRoom.friendlyError(e)}');
    }
  }

  Future<Position?> _getLocation({bool force = false}) async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          return null;
        }
      }
      return await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best);
    } catch (_) {
      if (force) rethrow;
      return null;
    }
  }

  Future<bool> _ensureRulesPrompt() async {
    if (app.rulesPromptSeen == true) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تذكير سريع'),
        content: const Text(
          '• الدخول من نفس المكان: امسح QR أو استخدم اتصال قريب.\n'
          '• لكل لعبة ٥ لآلئ لهذا الشهر.\n'
          '• الفوز ينقل لؤلؤة من الخاسر إذا كان لديه لؤلؤ.\n'
          '• إذا كان رصيدك ٠ لن تُخصم منك.',
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.right,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
    if (ok == true) {
      app.markRulesPromptSeen();
      return true;
    }
    return false;
  }

  // ------------ UI builders ------------

  Widget _buildCategoryPager() => GameCategoryStrip(
      app: app,
      categories: app.mainGames.keys.toList(),
      selected: _selectedCategory,
      onSelected: (category) {
        final games = app.mainGames[category] ?? const <String>[];
        app.setSelectedGame(games.isEmpty ? null : games.first,
            category: category);
        setState(() {});
      });

  Widget _buildGamesGrid() {
    final cat = _selectedCategory;
    final games = (cat != null)
        ? (app.mainGames[cat] ?? const <String>[])
        : const <String>[];

    if (games.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 24.0),
        child: Center(child: Text('لا توجد ألعاب في هذا القسم حاليًا')),
      );
    }

    Widget buildGameCard(String g) {
      final bool isSelected = g == _selectedGame;
      return GestureDetector(
        onTap: () {
          app.setSelectedGame(g, category: cat);
          setState(() {});
        },
        child: Semantics(
            button: true,
            selected: isSelected,
            label: app.gameLabel(g),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                      child: _GameCardImage(
                          gameId: g,
                          pngAsset: _pngForGame(g),
                          svgAsset: _svgForGame(g),
                          isSelected: isSelected)),
                  const SizedBox(height: 7),
                  Text(app.gameLabel(g),
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isSelected
                              ? const Color(0xFFFFB329)
                              : Colors.white)),
                ])),
      );
    }

    return ResponsiveCatalogGrid(
        itemCount: games.length,
        minTileHeight: 138,
        aspectRatio: .85,
        itemBuilder: (_, index) => buildGameCard(games[index]));
  }

  Widget _buildCreateJoinRow() => RoomActionCard(
      textDirection: app.isEnglish ? TextDirection.ltr : TextDirection.rtl,
      key: const ValueKey('games-start'),
      primary: true,
      title: app.tr(ar: 'إنزلي', en: 'Start'),
      subtitle: app.tr(
          ar: 'اللعبة المختارة: ${app.gameLabel(_selectedGame ?? '')}',
          en: 'Selected game: ${app.gameLabel(_selectedGame ?? '')}'),
      icon: Icons.add_box_outlined,
      onTap: _createRoomForSelectedGame);

  Widget _buildCurrentRoomSection() {
    final code = app.roomCode;
    if (code == null || code.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        RoomTimerBanner(
          code: code,
          token: app.token,
          dense: false,
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _openCurrentRoom,
          icon: const Icon(Icons.meeting_room_outlined),
          label: Text('العودة للروم الحالي ($code)'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = _selectedCategory ?? '—';
    final textDirection = app.isEnglish ? TextDirection.ltr : TextDirection.rtl;

    final scrollContent = SingleChildScrollView(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: widget.embedded ? 8 : 12,
        bottom: 12 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.embedded) ...[
            const _EmbeddedGamesTitle(),
            const SizedBox(height: 10),
          ],
          if (app.roomCode != null) _buildCurrentRoomSection(),
          _buildCreateJoinRow(),
          const SizedBox(height: 12),
          RoomActionCard(
              textDirection:
                  app.isEnglish ? TextDirection.ltr : TextDirection.rtl,
              key: const ValueKey('games-join'),
              title: app.tr(ar: 'شرّف', en: 'Join'),
              subtitle: app.tr(
                  ar: 'أدخل رمز الغرفة أو امسح QR',
                  en: 'Enter a room code or scan QR'),
              icon: Icons.qr_code_scanner,
              onTap: _scanAndJoin),
          const SizedBox(height: 20),
          Text(
              app.tr(
                  ar: 'اختر فئة اللعبة ثم حدّد اللعبة اللي تبيها',
                  en: 'Choose a category, then select your game'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 16),
          _buildCategoryPager(),
          GameSectionHeading(_categoryDisplayLabel(cat)),
          _buildGamesGrid(),
          const SizedBox(height: 20),
          const _ProximityHint(),
          const SizedBox(height: 32),
        ],
      ),
    );

    final content = widget.embedded
        ? ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            child: scrollContent,
          )
        : Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF34677A),
                  Color(0xFF232E4A),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: SafeArea(child: scrollContent),
          );

    if (widget.embedded) {
      return Directionality(
        textDirection: textDirection,
        child: content,
      );
    }

    return Directionality(
      textDirection: textDirection,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('ألعاب إنزلي'),
          centerTitle: true,
          elevation: 0,
        ),
        body: content,
      ),
    );
  }
}

class _EmbeddedGamesTitle extends StatelessWidget {
  const _EmbeddedGamesTitle();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 2,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          'ألعاب إنزلي',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.92),
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            height: 2,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProximityHint extends StatelessWidget {
  const _ProximityHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.qr_code_scanner, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'الانضمام يتم عن قرب: امسح QR أو استخدم الاتصال القريب (بلوتوث/واي‑فاي مباشر) وأنت بنفس المكان مع اللاعبين.',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _GameCardImage extends StatelessWidget {
  final String gameId;
  final String? pngAsset;
  final String? svgAsset;
  final bool isSelected;
  const _GameCardImage({
    required this.gameId,
    required this.isSelected,
    this.pngAsset,
    this.svgAsset,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isSelected ? const Color(0xFFE49A2C) : Colors.white24;
    final hasPng = pngAsset != null && pngAsset!.trim().isNotEmpty;
    final hasSvg = svgAsset != null && svgAsset!.trim().isNotEmpty;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: isSelected ? 2 : 1),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                )
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF2D6A7A), Color(0xFF23344A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Center(
              child: _iconOnlyVisual(hasPng: hasPng, hasSvg: hasSvg),
            ),
          ),
        ),
      ),
    );
  }

  Widget _svgOrFallback(bool hasSvg) {
    if (hasSvg) {
      return SvgPicture.asset(
        svgAsset!,
        fit: BoxFit.contain,
        alignment: Alignment.center,
        semanticsLabel: gameId,
        placeholderBuilder: (_) => _fallbackTitle(),
      );
    }
    return _fallbackTitle();
  }

  Widget _iconOnlyVisual({required bool hasPng, required bool hasSvg}) {
    if (hasPng) {
      return _iconCropForGame(
        gameId: gameId,
        child: Image.asset(
          pngAsset!,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => _svgOrFallback(hasSvg),
        ),
      );
    }
    if (hasSvg) {
      return _iconCropForGame(
        gameId: gameId,
        child: SvgPicture.asset(
          svgAsset!,
          fit: BoxFit.contain,
          alignment: Alignment.center,
          semanticsLabel: gameId,
          placeholderBuilder: (_) => _fallbackTitle(),
        ),
      );
    }
    return _fallbackTitle();
  }

  Widget _iconCropForGame({required String gameId, required Widget child}) {
    // كل الأيقونات الجديدة (PNG بدون نص) الآن متناسقة بنفس إطار القص.
    // القص الخاص القديم لبلياردو/دومنه كان يسبب ظهور مربع أسود ببعض المنصات.
    return _iconCrop(child: child);
  }

  Widget _iconCrop({
    required Widget child,
    Alignment alignment = const Alignment(0, 0.2),
    double widthFactor = 0.9,
    double heightFactor = 0.8,
  }) {
    return ClipRect(
      child: Align(
        // نقص بسيط من الأعلى لإخفاء الخط الرفيع الظاهر ببعض الأصول.
        alignment: alignment,
        widthFactor: widthFactor,
        heightFactor: heightFactor,
        child: child,
      ),
    );
  }

  Widget _fallbackTitle() {
    return Icon(
      Icons.sports_esports_rounded,
      color: Colors.white.withValues(alpha: 0.92),
      size: 30,
    );
  }
}
