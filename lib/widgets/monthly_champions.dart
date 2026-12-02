import 'dart:convert';
import 'package:flutter/material.dart';
import '../api_leaderboard.dart';
import '../state.dart';
import '../pages/player_profile_page.dart';
import 'challenge_rank_visuals.dart';
import 'gold_app_icon.dart';

DateTime lastCompletedMonth([DateTime? instant]) {
  final kuwait =
      (instant ?? DateTime.now()).toUtc().add(const Duration(hours: 3));
  return DateTime(kuwait.year, kuwait.month - 1);
}

/// Historical scores come only from the server's completed-month snapshots.
class MonthlyChampions extends StatefulWidget {
  const MonthlyChampions({super.key, required this.app});
  final AppState app;
  @override
  State<MonthlyChampions> createState() => _MonthlyChampionsState();
}

class _MonthlyChampionsState extends State<MonthlyChampions> {
  late DateTime _month;
  String? _game;
  int _generation = 0;
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  List<String> get _games =>
      widget.app.mainGames.values.expand((g) => g).toList();
  @override
  void initState() {
    super.initState();
    _month = lastCompletedMonth();
    _game = _games.firstOrNull;
    _load();
  }

  @override
  void didUpdateWidget(covariant MonthlyChampions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_games.contains(_game)) {
      _game = _games.firstOrNull;
      _load();
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    _rows = [];
    _error = null;
    _loading = _game != null;
    if (_game == null) return;
    try {
      final rows = await ApiLeaderboard.monthly(
          seasonYm: _month.year * 100 + _month.month,
          gameId: _game!,
          token: widget.app.token);
      if (!mounted || generation != _generation) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = widget.app.tr(
            ar: 'تعذر تحميل أبطال الشهر',
            en: 'Could not load monthly champions');
        _loading = false;
      });
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _load();
    });
  }

  void _open(Map<String, dynamic> row) {
    final id = row['userId']?.toString();
    if (id == null || id.isEmpty) return;
    widget.app.upsertUserProfile(id, {...row, 'id': id});
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => PlayerProfilePage(
                app: widget.app,
                playerName: row['displayName']?.toString() ?? '',
                userId: id)));
  }

  Widget _avatar(Map<String, dynamic> row, double size) {
    ImageProvider? image;
    try {
      if ((row['avatarBase64']?.toString() ?? '').isNotEmpty) {
        image = MemoryImage(base64Decode(row['avatarBase64']));
      } else if ((row['avatarPath']?.toString() ?? '').isNotEmpty) {
        image = NetworkImage(row['avatarPath']);
      }
    } catch (_) {/* Invalid old avatar falls back to initials. */}
    final name = row['displayName']?.toString() ?? '?';
    return buildAvatarThemeWidget(
        themeId: (row['themeId'] ?? row['frameId'])?.toString(),
        size: size,
        animate: false,
        child: CircleAvatar(
            radius: size / 2,
            backgroundColor: const Color(0xFF28485A),
            backgroundImage: image,
            child: image == null
                ? Text(name.isEmpty ? '?' : name.characters.first,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w800))
                : null));
  }

  Widget _podium(int rank, double size) {
    final row = _rows.where((r) => r['rank'] == rank).firstOrNull;
    if (row == null) return SizedBox(width: size);
    final gold = rank == 1
        ? const Color(0xFFFFBE40)
        : rank == 2
            ? const Color(0xFFD7E1EB)
            : const Color(0xFFDE955F);
    return Expanded(
        child: InkWell(
            key: ValueKey('champion-$rank'),
            onTap: () => _open(row),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (rank == 1)
                    const GoldAppIcon(slot: 15, size: 36)
                  else
                    Icon(Icons.emoji_events_outlined, color: gold, size: 24),
                  _avatar(row, size),
                  Text('$rank',
                      style: TextStyle(
                          color: gold,
                          fontSize: 20,
                          fontWeight: FontWeight.w900)),
                  Text('${row['displayName'] ?? ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, color: Colors.white)),
                ]))));
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    const gold = Color(0xFFFFB82E);
    const months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر'
    ];
    const enMonths = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    final label =
        '${(app.isEnglish ? enMonths : months)[_month.month - 1]} ${_month.year}';
    return Directionality(
        textDirection: app.isEnglish ? TextDirection.ltr : TextDirection.rtl,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 12),
          const Icon(Icons.emoji_events, color: gold, size: 34),
          Text(app.tr(ar: 'أبطال الشهر', en: 'Monthly champions'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Colors.white)),
          Text(
              app.tr(
                  ar: 'أفضل اللاعبين في اللعبة المختارة',
                  en: 'Top players in the selected game'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 16),
          Row(children: [
            IconButton(
                key: const ValueKey('champions-older'),
                tooltip: app.tr(ar: 'الشهر السابق', en: 'Previous month'),
                onPressed: _month.year > 2020 ? () => _changeMonth(-1) : null,
                icon: const Icon(Icons.chevron_right, color: Colors.white)),
            Expanded(
                child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        border: Border.all(color: gold),
                        borderRadius: BorderRadius.circular(30)),
                    child: Text(label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800)))),
            IconButton(
                key: const ValueKey('champions-newer'),
                tooltip: app.tr(ar: 'الشهر التالي', en: 'Next month'),
                onPressed: _month.isBefore(lastCompletedMonth())
                    ? () => _changeMonth(1)
                    : null,
                icon: Icon(Icons.chevron_left,
                    color: _month.isBefore(lastCompletedMonth())
                        ? Colors.white
                        : Colors.white30)),
          ]),
          const SizedBox(height: 14),
          if (!_loading && _error == null && _rows.isNotEmpty)
            LayoutBuilder(builder: (context, box) {
              final size = (box.maxWidth / 3 - 20).clamp(50.0, 100.0);
              return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                _podium(3, size * .85),
                _podium(1, size),
                _podium(2, size * .85)
              ]);
            }),
          if (_games.isNotEmpty)
            DropdownButtonFormField<String>(
                key: ValueKey('champions-game-$_game'),
                initialValue: _game,
                isExpanded: true,
                decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.style_outlined, color: gold),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30))),
                items: _games
                    .map((g) => DropdownMenuItem(
                        value: g, child: Text(app.gameLabel(g))))
                    .toList(),
                onChanged: (g) {
                  setState(() {
                    _game = g;
                    _load();
                  });
                }),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            TextButton.icon(
                onPressed: () {
                  setState(() {
                    _load();
                  });
                },
                icon: const Icon(Icons.refresh),
                label: Text(_error!))
          else if (_rows.isEmpty)
            Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                    app.tr(
                        ar: 'لا توجد نتائج محفوظة لهذا الشهر',
                        en: 'No saved results for this month'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70)))
          else ...[
            Container(
                decoration: BoxDecoration(
                    color: const Color(0xFF142D3C),
                    border: Border.all(color: Colors.white24),
                    borderRadius: BorderRadius.circular(24)),
                child: Column(
                    children: _rows
                        .map((row) => ListTile(
                              onTap: () => _open(row),
                              leading: SizedBox(
                                  width: 66,
                                  child: Row(children: [
                                    Text('${row['rank']}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w900)),
                                    const SizedBox(width: 6),
                                    _avatar(row, 38)
                                  ])),
                              title: Text('${row['displayName'] ?? ''}',
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(app.tr(
                                  ar: '${row['wins']} فوز • ${row['losses']} خسارة',
                                  en: '${row['wins']} wins • ${row['losses']} losses')),
                              trailing: Text(
                                  app.tr(
                                      ar: '${row['playedCount']} مباراة',
                                      en: '${row['playedCount']} games'),
                                  style: const TextStyle(color: gold)),
                            ))
                        .toList())),
          ],
        ]));
  }
}
