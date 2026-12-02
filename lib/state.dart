import 'dart:math' as math;
// lib/state.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_auth.dart';
import 'api_dewanyah.dart';
import 'api_notifications.dart';
import 'api_timeline.dart';
import 'api_user.dart';
import 'api_store.dart';
import 'challenge_rewards.dart';
import 'api_username.dart';
import 'api_users.dart';
import 'local_game_notifications.dart';
import 'push/one_signal_bridge.dart';

enum GameMode { solo, team, both }

/// ------------------------------
/// AppState (single source of truth)
/// ------------------------------
class AppState extends ChangeNotifier {
  // ---- Auth / user (from backend) ----
  String? token;
  String? userId;
  String? publicId;
  String? username;

  String? displayName;
  String? email;

  /// "لآلئ" used in UI (monthly/general wallet on the user model)
  int? creditPoints;

  /// رصيد الشراء (عملة المتجر) - يظهر لصاحب الحساب فقط
  int? creditBalance;
  DateTime? vipUntil;

  /// Permanent score / lifetime score (if you use it elsewhere)
  int? permanentScore;

  // ---- Legacy / optional fields (some UI references them) ----
  String? name; // fallback name for older UI
  String? phone;
  int? age;
  String? avatarPath;
  String? avatarBase64;
  Map<String, Map<String, dynamic>> userStats = {};
  Map<String, Map<String, dynamic>> userProfiles = {};

  // ---- App selections (used in leaderboard/profile pages) ----
  String? selectedCategory;
  String? selectedGame;

  // ---- Room ----
  String? roomCode;

  // ---- Profile extras ----
  String? bio50;
  String? activeSponsorCode;
  // اختيارات الثيم/الإطار/الكارت
  String? themeId;
  String? frameId;
  String? cardId;
  Set<String> freeThemesOwned = {};
  Set<String> earnedRewardIds = {};
  List<ChallengeReward> challengeRewards = [];
  // إعدادات محلية
  String? language; // e.g. 'ar' / 'en'
  bool? soundMuted;
  bool? profilePrivate;
  bool biometricEnabled = false;
  bool? rulesPromptSeen;
  bool? tutorialSeen;
  // لآلئ شهرية لكل لعبة (تُعاد شهرياً إلى 5 لكل لعبة)
  DateTime? phoneVerifiedAt;
  DateTime? phoneVerificationDueAt;
  Map<String, int> gamePearls = <String, int>{};
  // تقدم المستوى الحالي لكل لعبة. الفوز يزيده فوراً، والخسارة تنقصه بعد 3 خسارات.
  Map<String, int> gameBadgeProgress = <String, int>{};
  String? pearlsResetMonth; // YYYY-MM
  List<Map<String, dynamic>> ownedDewanyahs = <Map<String, dynamic>>[];
  Set<String> joinedDewanyahIds = <String>{};
  List<Map<String, dynamic>> managedBoards = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> badges = <Map<String, dynamic>>[];
  Map<String, int> badgeCounts = <String, int>{};
  Map<String, dynamic>? bestBadge;
  Set<String> playedGameIds = <String>{};
  List<AppNotificationEntry> notifications = <AppNotificationEntry>[];
  DateTime? _timelineNotificationsSeenAt;
  DateTime? _serverNotificationsSyncedAt;
  DateTime? _notificationsClearedAt;
  bool _badgesSnapshotInitialized = false;

  // ---- Local demo data (used by old leaderboard/player profile/timeline) ----
  final List<TimelineEntry> timeline = <TimelineEntry>[];

  /// Categories used by LeaderboardPage (old “filters” UI)
  final List<String> categories = const <String>[
    'جنجفة',
    'ألعاب شعبية',
    'رياضة',
  ];

  /// Games per category used by LeaderboardPage
  Set<String> hiddenGameIds = <String>{};
  Map<String, List<String>> get mainGames => {
        for (final e in games.entries)
          if (e.value.any((g) => !hiddenGameIds.contains(g)))
            e.key: e.value.where((g) => !hiddenGameIds.contains(g)).toList()
      };

  void applyHiddenGames(List<dynamic> ids) {
    final next = ids.map((e) => e.toString()).toSet();
    if (setEquals(next, hiddenGameIds) && !next.contains(selectedGame)) return;
    hiddenGameIds = next;
    if (selectedCategory != null &&
        !(games[selectedCategory] ?? const <String>[])
            .any((g) => !next.contains(g))) {
      selectedCategory = games.entries
          .where((e) => e.value.any((g) => !next.contains(g)))
          .map((e) => e.key)
          .firstOrNull;
    }
    if (hiddenGameIds.contains(selectedGame)) selectedGame = null;
    notifyListeners();
  }

  final Map<String, List<String>> games = const <String, List<String>>{
    'جنجفة': ['كوت', 'بلوت', 'تريكس', 'هند', 'سبيتة', 'اونو', 'دفان'],
    'ألعاب شعبية': ['شطرنج', 'دامه', 'كيرم', 'دومنه', 'طاوله', 'جاكارو'],
    'رياضة': [
      'بلياردو',
      'بيبيفوت',
      'قدم',
      'سله',
      'طائره',
      'بولنج',
      'بادل',
      'تنس طاولة',
      'تنس ارضي'
    ],
  };

  /// تحديد وضع اللعب لكل لعبة (solo / team / both)
  static const Map<String, GameMode> _gameModes = {
    'كوت': GameMode.team,
    'بلوت': GameMode.team,
    'تريكس': GameMode.solo,
    'هند': GameMode.both,
    'سبيتة': GameMode.both,
    'اونو': GameMode.solo,
    'دفان': GameMode.team,
    'شطرنج': GameMode.solo,
    'دامه': GameMode.solo,
    'كيرم': GameMode.team,
    'دومنه': GameMode.solo,
    'طاوله': GameMode.solo,
    'بلياردو': GameMode.solo,
    'جاكارو': GameMode.team,
    'بيبيفوت': GameMode.both,
    'قدم': GameMode.team,
    'سله': GameMode.team,
    'طائره': GameMode.team,
    'بولنج': GameMode.both,
    'بادل': GameMode.team,
    'تنس طاولة': GameMode.both,
    'تنس ارضي': GameMode.both,
    'كونكان': GameMode.team,
  };

  GameMode gameMode(String game) {
    final key = game.trim();
    return _gameModes[key] ?? GameMode.both;
  }

  /// Optional local profiles (used by PlayerProfilePage.profile())
  final Map<String, PlayerProfile> _profiles = <String, PlayerProfile>{};

  /// Local per-game stats (used by pointsOf / winsOf / lossesOf)
  /// key format: "$playerName|$game"
  final Map<String, _LocalStats> _stats = <String, _LocalStats>{};

  bool get isSignedIn => (token != null &&
      token!.isNotEmpty &&
      userId != null &&
      userId!.isNotEmpty);
  bool get isEnglish {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return false;
    }
    return (language ?? 'ar') == 'en';
  }

  bool _refreshingSession = false;
  DateTime? _lastSessionRefreshAt;

  /// Helper to pick localized strings without a full i18n system.
  String tr({required String ar, required String en}) => isEnglish ? en : ar;
  String gameLabel(String name) {
    final n = name.trim();
    if (!isEnglish) return n;
    const map = {
      'بلوت': 'Baloot',
      'كوت': 'Kout',
      'تريكس': 'Trex',
      'هند': 'Hind',
      'سبيتة': 'Spita',
      'اونو': 'Uno',
      'دفان': 'Dafan',
      'شطرنج': 'Chess',
      'دامه': 'Checkers',
      'كيرم': 'Carrom',
      'دومنه': 'Domino',
      'طاوله': 'Backgammon',
      'بلياردو': 'Billiards',
      'جاكارو': 'Jackaroo',
      'بيبيفوت': 'Baby Foot',
      'قدم': 'Football',
      'سله': 'Basketball',
      'طائره': 'Volleyball',
      'بولنج': 'Bowling',
      'بادل': 'Padel',
      'تنس طاولة': 'Table Tennis',
      'تنس ارضي': 'Tennis',
      'كونكان': 'Conkan',
    };
    return map[n] ?? n;
  }

  String categoryLabel(String name) {
    final n = name.trim();
    if (!isEnglish) return n;
    const map = {
      'جنجفة': 'Card Games',
      'ألعاب شعبية': 'Popular Games',
      'رياضة': 'Sports',
    };
    return map[n] ?? n;
  }

  /// Convenience alias if you ever used "pearls" in older code.
  int get pearls => creditPoints ?? 0;
  int get storeCredit => creditBalance ?? 0;
  bool get hasActiveVip =>
      vipUntil != null && vipUntil!.isAfter(DateTime.now());

  /// ------------------------------
  /// Persistence (SharedPreferences)
  /// ------------------------------
  static const _kAuthKey = 'inzeli_auth_v1';

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_kAuthKey);
    if (raw == null || raw.isEmpty) return;

    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;

      token = (m['token'] as String?)?.trim();
      userId = (m['userId'] as String?)?.trim();
      publicId = (m['publicId'] as String?)?.trim();
      username = (m['username'] as String?)?.trim();

      displayName = m['displayName'] as String?;
      email = m['email'] as String?;

      creditPoints = (m['creditPoints'] as num?)?.toInt();
      creditBalance = (m['creditBalance'] as num?)?.toInt();
      final rawVipUntil = m['vipUntil']?.toString();
      vipUntil = rawVipUntil == null || rawVipUntil.isEmpty
          ? null
          : DateTime.tryParse(rawVipUntil);
      permanentScore = (m['permanentScore'] as num?)?.toInt();

      name = m['name'] as String?;
      phone = m['phone'] as String?;
      final rawAge = m['age'];
      if (rawAge is num) age = rawAge.toInt();
      avatarPath = m['avatarPath'] as String?;
      avatarBase64 = m['avatarBase64'] as String?;

      selectedCategory = m['selectedCategory'] as String?;
      selectedGame = m['selectedGame'] as String?;
      roomCode = m['roomCode'] as String?;

      bio50 = m['bio50'] as String?;
      activeSponsorCode = m['activeSponsorCode'] as String?;
      themeId = m['themeId'] as String?;
      frameId = m['frameId'] as String?;
      cardId = m['cardId'] as String?;
      language = m['language'] as String?;
      soundMuted = m['soundMuted'] as bool?;
      profilePrivate = m['profilePrivate'] as bool?;
      biometricEnabled = m['biometricEnabled'] as bool? ?? false;
      tutorialSeen = m['tutorialSeen'] as bool?;
      final rawFreeThemes = m['freeThemesOwned'];
      if (rawFreeThemes is List) {
        freeThemesOwned = rawFreeThemes.map((e) => e.toString()).toSet();
      }
      _readRewardSnapshot(m);
      phoneVerifiedAt =
          DateTime.tryParse((m['phoneVerifiedAt'] ?? '').toString());
      phoneVerificationDueAt =
          DateTime.tryParse((m['phoneVerificationDueAt'] ?? '').toString());
      final rawGamePearls = m['gamePearls'];
      if (rawGamePearls is Map) {
        gamePearls = rawGamePearls
            .map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0));
      }
      final rawGameBadgeProgress = m['gameBadgeProgress'];
      if (rawGameBadgeProgress is Map) {
        gameBadgeProgress = rawGameBadgeProgress
            .map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0));
      }
      _applyPlayedGames(m);
      rulesPromptSeen = m['rulesPromptSeen'] as bool?;
      pearlsResetMonth = m['pearlsResetMonth'] as String?;
      final rawDew = m['ownedDewanyahs'];
      if (rawDew is List) {
        ownedDewanyahs =
            rawDew.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      final rawJoined = m['joinedDewanyahIds'];
      if (rawJoined is List) {
        joinedDewanyahIds = rawJoined.map((e) => e.toString()).toSet();
      }
      final rawBoards = m['managedBoards'];
      if (rawBoards is List) {
        managedBoards =
            rawBoards.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      _applyBadges(m, notify: false);
      final rawStats = m['userStats'];
      if (rawStats is Map) {
        userStats = rawStats.map((k, v) =>
            MapEntry(k.toString(), Map<String, dynamic>.from(v as Map)));
      }
      final rawProfiles = m['userProfiles'];
      if (rawProfiles is Map) {
        userProfiles = rawProfiles.map((k, v) =>
            MapEntry(k.toString(), Map<String, dynamic>.from(v as Map)));
      }
      final rawTimeline = m['timeline'];
      if (rawTimeline is List) {
        timeline
          ..clear()
          ..addAll(rawTimeline.whereType<Map>().map((e) {
            return TimelineEntry(
              kind: (e['kind'] ?? 'match').toString(),
              game: (e['game'] ?? '').toString(),
              roomCode: (e['roomCode'] ?? '').toString(),
              winner: (e['winner'] ?? '').toString(),
              winners:
                  (e['winners'] as List?)?.map((x) => x.toString()).toList() ??
                      const [],
              losers:
                  (e['losers'] as List?)?.map((x) => x.toString()).toList() ??
                      const [],
              ts: DateTime.tryParse((e['ts'] ?? '').toString()) ??
                  DateTime.now(),
              meta: e['meta'] is Map
                  ? Map<String, dynamic>.from(e['meta'] as Map)
                  : null,
            );
          }));
      }
      final rawLocalStats = m['localStats'];
      if (rawLocalStats is Map) {
        _stats
          ..clear()
          ..addEntries(rawLocalStats.entries.map((e) {
            final v = e.value;
            final stats = _LocalStats();
            if (v is Map) {
              stats.points = (v['points'] as num?)?.toInt() ?? 0;
              stats.wins = (v['wins'] as num?)?.toInt() ?? 0;
              stats.losses = (v['losses'] as num?)?.toInt() ?? 0;
            }
            return MapEntry(e.key.toString(), stats);
          }));
      }
      final rawNotifications = m['notifications'];
      if (rawNotifications is List) {
        notifications = rawNotifications
            .whereType<Map>()
            .map((e) => AppNotificationEntry.fromJson(
                  Map<String, dynamic>.from(e),
                ))
            .toList();
      }
      pruneNotifications();
      _notificationsClearedAt =
          DateTime.tryParse((m['notificationsClearedAt'] ?? '').toString());
      final rawSeenAt = m['timelineNotificationsSeenAt']?.toString();
      _timelineNotificationsSeenAt = rawSeenAt == null || rawSeenAt.isEmpty
          ? null
          : DateTime.tryParse(rawSeenAt);
      final rawServerSeenAt = m['serverNotificationsSyncedAt']?.toString();
      _serverNotificationsSyncedAt =
          rawServerSeenAt == null || rawServerSeenAt.isEmpty
              ? null
              : DateTime.tryParse(rawServerSeenAt);
    } catch (_) {
      // ignore bad local cache
    }

    await _resetPearlsIfNeeded();
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    final data = <String, dynamic>{
      'token': token,
      'userId': userId,
      'publicId': publicId,
      'username': username,
      'displayName': displayName,
      'email': email,
      'creditPoints': creditPoints,
      'creditBalance': creditBalance,
      'vipUntil': vipUntil?.toIso8601String(),
      'permanentScore': permanentScore,
      'name': name,
      'phone': phone,
      'age': age,
      'avatarPath': avatarPath,
      'avatarBase64': avatarBase64,
      'selectedCategory': selectedCategory,
      'selectedGame': selectedGame,
      'roomCode': roomCode,
      'bio50': bio50,
      'activeSponsorCode': activeSponsorCode,
      'themeId': themeId,
      'frameId': frameId,
      'cardId': cardId,
      'language': language,
      'soundMuted': soundMuted,
      'profilePrivate': profilePrivate,
      'biometricEnabled': biometricEnabled,
      'tutorialSeen': tutorialSeen ?? false,
      'freeThemesOwned': freeThemesOwned.toList(),
      'ownedRewardIds': earnedRewardIds.toList(),
      'rewards': challengeRewards.map((reward) => reward.toJson()).toList(),
      'phoneVerifiedAt': phoneVerifiedAt?.toIso8601String(),
      'phoneVerificationDueAt': phoneVerificationDueAt?.toIso8601String(),
      'gamePearls': gamePearls,
      'gameBadgeProgress': gameBadgeProgress,
      'rulesPromptSeen': rulesPromptSeen ?? false,
      'pearlsResetMonth': pearlsResetMonth,
      'ownedDewanyahs': ownedDewanyahs,
      'joinedDewanyahIds': joinedDewanyahIds.toList(),
      'managedBoards': managedBoards,
      'badges': badges,
      'badgeCounts': badgeCounts,
      'bestBadge': bestBadge,
      'playedGames': playedGameIds.toList(),
      'notifications': notifications.map((e) => e.toJson()).toList(),
      'notificationsClearedAt': _notificationsClearedAt?.toIso8601String(),
      'timelineNotificationsSeenAt':
          _timelineNotificationsSeenAt?.toIso8601String(),
      'serverNotificationsSyncedAt':
          _serverNotificationsSyncedAt?.toIso8601String(),
      'userStats': userStats,
      'userProfiles': userProfiles,
      'timeline': timeline
          .map((t) => {
                'kind': t.kind,
                'game': t.game,
                'roomCode': t.roomCode,
                'winner': t.winner,
                'winners': t.winners,
                'losers': t.losers,
                'ts': t.ts.toIso8601String(),
                if (t.meta != null) 'meta': t.meta,
              })
          .toList(),
      'localStats': _stats.map((k, v) => MapEntry(k, {
            'points': v.points,
            'wins': v.wins,
            'losses': v.losses,
          })),
    };
    await sp.setString(_kAuthKey, jsonEncode(data));
  }

  // جعل الحفظ متاحاً للصفحات الأخرى بشكل آمن
  Future<void> saveState() => _save();

  void pruneNotifications() {
    final cutoff = DateTime.now().subtract(const Duration(hours: 24));
    notifications.removeWhere((e) => e.createdAt.isBefore(cutoff));
  }

  void receivePush(Map<String, dynamic> item) {
    if (!isSignedIn) return;
    final data = item['data'] is Map
        ? Map<String, dynamic>.from(item['data'])
        : <String, dynamic>{};
    final recipients = data['recipientUserIds'];
    if (recipients is List && !recipients.contains(userId)) return;
    final recipient = data['recipientUserId']?.toString();
    if (recipient != null && recipient != userId) return;
    final serverId = data['inAppNotificationId']?.toString();
    addNotification(
      id: data['notificationKey'] != null
          ? 'notice:${data['notificationKey']}'
          : serverId != null
              ? 'server:$serverId'
              : 'push:${item['id']}',
      type: (data['type'] ?? 'push').toString(),
      title: (item['title'] ?? 'انزلي').toString(),
      body: (item['body'] ?? '').toString(),
      createdAt: DateTime.tryParse((item['createdAt'] ?? '').toString()),
      data: data,
    );
  }

  int get unreadNotificationCount =>
      notifications.where((entry) => !entry.read).length;

  void addNotification({
    required String type,
    required String title,
    required String body,
    String? id,
    DateTime? createdAt,
    Map<String, dynamic>? data,
  }) {
    pruneNotifications();
    final at = createdAt ?? DateTime.now();
    if (_notificationsClearedAt != null &&
        !at.isAfter(_notificationsClearedAt!)) {
      return;
    }
    if (at.isBefore(DateTime.now().subtract(const Duration(hours: 24)))) return;
    final key = (id == null || id.trim().isEmpty)
        ? '$type:${at.microsecondsSinceEpoch}:${title.hashCode}'
        : id.trim();
    if (notifications.any((entry) => entry.id == key)) return;
    notifications.insert(
      0,
      AppNotificationEntry(
        id: key,
        type: type,
        title: title,
        body: body,
        createdAt: at,
        read: false,
        data: data ?? const <String, dynamic>{},
      ),
    );
    if (notifications.length > 80) {
      notifications = notifications.take(80).toList();
    }
    unawaited(_save());
    notifyListeners();
  }

  void markNotificationsRead() {
    if (notifications.every((entry) => entry.read)) return;
    notifications =
        notifications.map((entry) => entry.copyWith(read: true)).toList();
    unawaited(_save());
    notifyListeners();
  }

  void clearNotifications() {
    if (notifications.isEmpty) return;
    notifications = <AppNotificationEntry>[];
    _serverNotificationsSyncedAt = DateTime.now();
    _notificationsClearedAt = _serverNotificationsSyncedAt;
    unawaited(_save());
    notifyListeners();
  }

  Future<void> refreshServerNotifications() async {
    final auth = token;
    if (auth == null || auth.isEmpty) return;
    pruneNotifications();
    notifyListeners();
    try {
      for (final push in await OneSignalBridge.deliveredNotifications()) {
        receivePush(push);
      }
      final list = await ApiNotifications.list(
        token: auth,
        limit: 100,
        since: _serverNotificationsSyncedAt,
      );
      if (list.isEmpty) return;

      DateTime? newest;
      for (final item in list.reversed) {
        final createdAt =
            DateTime.tryParse((item['createdAt'] ?? '').toString()) ??
                DateTime.now();
        if (newest == null || createdAt.isAfter(newest)) {
          newest = createdAt;
        }
        final id = (item['id'] ?? '').toString().trim();
        final notificationKey =
            item['data'] is Map ? item['data']['notificationKey'] : null;
        addNotification(
          id: notificationKey != null
              ? 'notice:$notificationKey'
              : id.isEmpty
                  ? null
                  : 'server:$id',
          type: (item['type'] ?? 'info').toString(),
          title: (item['title'] ?? '').toString(),
          body: (item['body'] ?? '').toString(),
          createdAt: createdAt,
          data: item['data'] is Map
              ? Map<String, dynamic>.from(item['data'] as Map)
              : const <String, dynamic>{},
        );
      }

      if (newest != null) {
        _serverNotificationsSyncedAt = newest;
        await _save();
      }
    } catch (_) {
      // إشعارات السيرفر best-effort ولا توقف استخدام التطبيق.
    }
  }

  void _readRewardSnapshot(Map<String, dynamic> data) {
    if (data['ownedRewardIds'] case final List ids) {
      earnedRewardIds = ids.map((id) => id.toString()).toSet();
    }
    if (data['rewards'] case final List rewards) {
      challengeRewards = rewards
          .whereType<Map>()
          .map((reward) =>
              ChallengeReward.fromJson(Map<String, dynamic>.from(reward)))
          .toList();
    }
  }

  Future<void> applyRewardSnapshot(Map<String, dynamic> data,
      {bool notify = true}) async {
    _readRewardSnapshot(data);
    await _save();
    if (notify) notifyListeners();
  }

  Future<bool> refreshChallengeRewards() async {
    final auth = token;
    final account = userId;
    if (auth == null || auth.isEmpty || account == null) return false;
    try {
      final data = await ApiStore.challenges(token: auth);
      // A delayed response must never carry rewards into another account.
      if (token != auth || userId != account) return false;
      await applyRewardSnapshot(data);
      return true;
    } catch (_) {
      // Offline/older-server responses do not erase permanent cached ownership.
      return false;
    }
  }

  Future<bool> equipChallengeReward(String id) async {
    final auth = token;
    final account = userId;
    if (auth == null || account == null || !earnedRewardIds.contains(id)) {
      return false;
    }
    try {
      final banner = id.startsWith('reward_banner_');
      final field = banner ? 'cardId' : 'themeId';
      final result = await ApiStore.applySelection(
          token: auth, themeId: banner ? null : id, cardId: banner ? id : null);
      if (token != auth || userId != account || result[field] != id) {
        return false;
      }
      if (banner) {
        cardId = id;
      } else {
        themeId = id;
      }
      await _save();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Save frame and banner together only after the server accepts both IDs.
  Future<bool> applyProfileAppearance(
      {required String? selectedThemeId,
      required String? selectedCardId}) async {
    final auth = token;
    final account = userId;
    if (auth == null || account == null) return false;
    for (final id in [selectedThemeId, selectedCardId]) {
      if (id != null &&
          id.startsWith('reward_') &&
          !earnedRewardIds.contains(id)) {
        return false;
      }
    }
    try {
      final updated = await updateMyProfile(
          token: auth,
          themeId: selectedThemeId,
          cardId: selectedCardId,
          includeThemeId: true,
          includeCardId: true);
      if (updated == null || token != auth || userId != account) return false;
      if (updated['themeId'] != selectedThemeId ||
          updated['cardId'] != selectedCardId) {
        return false;
      }
      themeId = selectedThemeId;
      cardId = selectedCardId;
      await _save();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> applyAchievementSnapshot(Map<String, dynamic> data,
      {bool notify = true}) async {
    final snapshotOwner = data['userId'] ?? data['id'];
    if (snapshotOwner != null && snapshotOwner.toString() != userId) return;
    if (data.containsKey('phoneVerifiedAt')) {
      phoneVerifiedAt =
          DateTime.tryParse((data['phoneVerifiedAt'] ?? '').toString());
    }
    if (data.containsKey('phoneVerificationDueAt')) {
      phoneVerificationDueAt =
          DateTime.tryParse((data['phoneVerificationDueAt'] ?? '').toString());
    }
    final rawGamePearls = data['gamePearls'];
    if (rawGamePearls is Map) {
      final now = DateTime.now().toUtc().add(const Duration(hours: 3));
      pearlsResetMonth = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      gamePearls = rawGamePearls
          .map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0));
    }
    final rawGameBadgeProgress = data['gameBadgeProgress'];
    if (rawGameBadgeProgress is Map) {
      gameBadgeProgress = rawGameBadgeProgress.map((k, v) {
        final old = gameBadgeProgress[k.toString()] ?? 5;
        return MapEntry(k.toString(),
            math.max((v as num?)?.toInt() ?? 5, old >= 10 ? old : 5));
      });
    }
    // Bind authoritative per-game results to the stable user ID. Display names
    // can change, and an older server may omit gameStats entirely.
    final snapshotUserId = data['userId']?.toString();
    if (userId != null &&
        snapshotUserId == userId &&
        data['gameStats'] is Map) {
      userStats[userId!] = Map<String, dynamic>.from(data);
    }
    _applyBadges(data, notify: notify);
    _applyPlayedGames(data);
    await _save();
    notifyListeners();
  }

  void _applyPlayedGames(Map<String, dynamic> data) {
    final rawPlayedGames = data['playedGames'];
    if (rawPlayedGames is! List) return;
    playedGameIds = rawPlayedGames
        .map((e) => e.toString().trim())
        .where((gameId) => gameId.isNotEmpty)
        .toSet();
  }

  void _applyBadges(Map<String, dynamic> data, {bool notify = true}) {
    final hadSnapshot = _badgesSnapshotInitialized;
    final previousCounts = Map<String, int>.from(badgeCounts);
    final rawBadges = data['badges'];
    final rawCounts = data['badgeCounts'];
    final rawBest = data['bestBadge'];
    final hasBadgePayload =
        rawBadges is List || rawCounts is Map || rawBest is Map;

    if (rawBadges is List) {
      badges = rawBadges
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    if (rawCounts is Map) {
      badgeCounts = rawCounts.map(
        (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
      );
    } else if (badges.isNotEmpty) {
      final counts = <String, int>{};
      for (final b in badges) {
        final label = (b['label'] ?? '').toString();
        if (label.isEmpty) continue;
        counts[label] =
            (counts[label] ?? 0) + ((b['count'] as num?)?.toInt() ?? 0);
      }
      badgeCounts = counts;
    }

    if (rawBest is Map) {
      bestBadge = Map<String, dynamic>.from(rawBest);
    } else if (badges.isNotEmpty) {
      final sorted = List<Map<String, dynamic>>.from(badges)
        ..sort((a, b) => ((b['threshold'] as num?)?.toInt() ?? 0)
            .compareTo((a['threshold'] as num?)?.toInt() ?? 0));
      bestBadge = sorted.first;
    } else if (rawBadges is List) {
      bestBadge = null;
    }

    if (!hasBadgePayload) return;
    _badgesSnapshotInitialized = true;
    if (notify && hadSnapshot) {
      _notifyBadgeCountIncreases(previousCounts);
    }
  }

  void _notifyBadgeCountIncreases(Map<String, int> previousCounts) {
    final gained = badgeCounts.entries
        .where((e) => e.value > (previousCounts[e.key] ?? 0))
        .map((e) => e.key)
        .toList();
    if (gained.isEmpty) return;
    gained.sort((a, b) =>
        badgeThresholdForLabel(b).compareTo(badgeThresholdForLabel(a)));
    final label = gained.first;
    final displayLabel = badgeDisplayLabel(label);
    final count = badgeCounts[label] ?? 0;
    addNotification(
      id: 'badge-progress:$label:$count',
      type: 'badge',
      title: 'مستواك تثبّت',
      body: 'وصلت مستوى $displayLabel مرة ثانية. إذا تعديته يزيد مستواك.',
      data: {'label': label, 'count': count},
    );
    unawaited(LocalGameNotifications.show(
      id: LocalGameNotifications.idFor('badge-progress:$label:$count'),
      title: 'مستواك تثبّت',
      body:
          'وصلت مستوى $displayLabel مرة ثانية. حافظت عليه، وإذا تعديته يزيد مستواك.',
    ));
  }

  int badgeCountForLabel(String label) => badgeCounts[label] ?? 0;

  String? bestBadgeLabel() {
    final label = bestBadge?['label']?.toString();
    return (label == null || label.isEmpty) ? null : label;
  }

  int bestBadgeThreshold() {
    final explicit = (bestBadge?['threshold'] as num?)?.toInt();
    if (explicit != null && explicit > 0) return explicit;
    return badgeThresholdForLabel(bestBadgeLabel());
  }

  static int badgeThresholdForLabel(String? label) {
    return switch ((label ?? '').trim()) {
      'عليمي' || 'Beginner' => 5,
      'يمشي حاله' || 'Advance' || 'Good' => 10,
      'زين' || 'محترف' || 'Professional' => 15,
      'فنان' || 'أسطوري' || 'Legend' || 'Legendary' => 20,
      'فلتة' || 'فلته' || 'أحسن واحد' || 'احسن واحد' || 'GOAT' || 'Best' => 30,
      _ => 0,
    };
  }

  static String badgeDisplayLabel(String? label) {
    return switch ((label ?? '').trim()) {
      'Advance' || 'يمشي حاله' || 'Good' => 'زين',
      'Professional' || 'زين' || 'محترف' => 'محترف',
      'Legend' || 'Legendary' || 'فنان' || 'أسطوري' => 'أسطوري',
      'GOAT' ||
      'Best' ||
      'فلتة' ||
      'فلته' ||
      'أحسن واحد' ||
      'احسن واحد' =>
        'أحسن واحد',
      'Beginner' || 'عليمي' => 'عليمي',
      _ => (label ?? '').trim(),
    };
  }

  static int badgeThresholdForPearls(int pearls) {
    if (pearls >= 30) return 30;
    if (pearls >= 20) return 20;
    if (pearls >= 15) return 15;
    if (pearls >= 10) return 10;
    if (pearls >= 5) return 5;
    return 0;
  }

  void upsertUserStats(String key, Map<String, dynamic> stats) {
    userStats[key] = stats;
    _save();
    notifyListeners();
  }

  void upsertUserProfile(String key, Map<String, dynamic> profile) {
    userProfiles[key] = profile;
    _save();
    notifyListeners();
  }

  /// Called after login/register:
  /// expects response shape:
  /// { token: "...", user: { id, displayName, email, creditPoints, permanentScore } }
  Future<void> setAuthFromBackend({
    required String token,
    required Map<String, dynamic> user,
  }) async {
    String? asNullableString(dynamic value) {
      if (value == null) return null;
      final s = value.toString().trim();
      return s.isEmpty ? null : s;
    }

    final previousUserId = userId;
    final nextUserId = (user['id'] ?? user['userId'] ?? '').toString();
    if (previousUserId != nextUserId) {
      gamePearls = {};
      gameBadgeProgress = {};
      phoneVerifiedAt = null;
      phoneVerificationDueAt = null;
      pearlsResetMonth = null;
      earnedRewardIds = {};
      challengeRewards = [];
      if (themeId?.startsWith('reward_') ?? false) themeId = null;
      if (frameId?.startsWith('reward_') ?? false) frameId = null;
      if (cardId?.startsWith('reward_') ?? false) cardId = null;
    }
    this.token = token;

    // support both `id` and `userId` keys
    userId = (user['id'] ?? user['userId'] ?? '').toString();
    publicId = (user['publicId'] ?? '').toString();
    username = (user['username'] as String?)?.trim();

    displayName = (user['displayName'] ?? user['name'])?.toString();
    email = (user['email'])?.toString();

    creditPoints = (user['creditPoints'] as num?)?.toInt();
    creditBalance = (user['creditBalance'] as num?)?.toInt();
    vipUntil = DateTime.tryParse((user['vipUntil'] ?? '').toString());
    permanentScore = (user['permanentScore'] as num?)?.toInt();
    themeId = asNullableString(user['themeId']) ?? themeId;
    frameId = asNullableString(user['frameId']) ?? frameId;
    cardId = asNullableString(user['cardId']) ?? cardId;
    avatarBase64 = asNullableString(user['avatarBase64']) ?? avatarBase64;
    avatarPath = asNullableString(user['avatarPath']) ?? avatarPath;
    if (user.containsKey('phoneVerifiedAt')) {
      phoneVerifiedAt =
          DateTime.tryParse((user['phoneVerifiedAt'] ?? '').toString());
    }
    if (user.containsKey('phoneVerificationDueAt')) {
      phoneVerificationDueAt =
          DateTime.tryParse((user['phoneVerificationDueAt'] ?? '').toString());
    }
    final rawGamePearls = user['gamePearls'];
    if (rawGamePearls is Map) {
      final now = DateTime.now().toUtc().add(const Duration(hours: 3));
      pearlsResetMonth = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      gamePearls = rawGamePearls
          .map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0));
    }
    final rawGameBadgeProgress = user['gameBadgeProgress'];
    if (rawGameBadgeProgress is Map) {
      gameBadgeProgress = rawGameBadgeProgress
          .map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0));
    }
    _applyBadges(user);
    _applyPlayedGames(user);

    // optional fallbacks
    name = displayName ?? name;
    phone = user['phone']?.toString() ?? phone;
    age = (user['age'] as num?)?.toInt() ?? age;

    // fetch timeline from server (best-effort)
    syncTimelineFromServer();
    unawaited(refreshServerNotifications());
    unawaited(OneSignalBridge.syncSignedInUser(userId));
    unawaited(refreshChallengeRewards());

    final profileSnapshot = <String, dynamic>{
      if (userId != null && userId!.isNotEmpty) 'id': userId,
      if (publicId != null && publicId!.isNotEmpty) 'publicId': publicId,
      if (username != null) 'username': username,
      if (displayName != null && displayName!.isNotEmpty)
        'displayName': displayName,
      if (avatarBase64 != null && avatarBase64!.isNotEmpty)
        'avatarBase64': avatarBase64,
      if (avatarPath != null && avatarPath!.isNotEmpty)
        'avatarPath': avatarPath,
      if (themeId != null && themeId!.isNotEmpty) 'themeId': themeId,
      if (frameId != null && frameId!.isNotEmpty) 'frameId': frameId,
      if (cardId != null && cardId!.isNotEmpty) 'cardId': cardId,
    };
    if (profileSnapshot.isNotEmpty) {
      if (userId != null && userId!.isNotEmpty) {
        userProfiles[userId!] = Map<String, dynamic>.from(profileSnapshot);
      }
      if (publicId != null && publicId!.isNotEmpty) {
        userProfiles[publicId!] = Map<String, dynamic>.from(profileSnapshot);
      }
    }

    await _save();
    notifyListeners();
  }

  Future<void> setAvatarPath(String path) async {
    avatarPath = path;
    await _save();
    notifyListeners();
    await syncProfileToServer();
  }

  Future<void> setAvatarBytes(Uint8List bytes, {String? fallbackPath}) async {
    avatarBase64 = base64Encode(bytes);
    if (fallbackPath != null) avatarPath = fallbackPath;
    await _save();
    notifyListeners();
    await syncProfileToServer();
  }

  Future<void> removeAvatar() async {
    avatarBase64 = null;
    avatarPath = null;

    for (final key in [userId, publicId, displayName, name]) {
      if (key == null || key.isEmpty) continue;
      final profile = userProfiles[key];
      if (profile == null) continue;
      profile.remove('avatarBase64');
      profile.remove('avatarPath');
      profile.remove('avatarUrl');
    }

    await _save();
    notifyListeners();

    final auth = token;
    if (auth == null || auth.isEmpty) return;
    await updateMyProfile(
      token: auth,
      avatarBase64: '',
      avatarPath: '',
    );
  }

  Future<void> claimUsername(String value) async {
    final auth = token;
    if (auth == null || auth.isEmpty) {
      throw const UsernameException('USERNAME_SAVE_FAILED');
    }
    final result = await ApiUsernames.claim(value, token: auth);
    username = result['username'] as String;
    for (final key in [userId, publicId, displayName, name]) {
      if (key != null && userProfiles[key] != null) {
        userProfiles[key]!['username'] = username;
      }
    }
    await _save();
    notifyListeners();
  }

  Future<bool> syncProfileToServer({
    bool includeAvatarData = true,
    bool includeThemeData = true,
  }) async {
    final auth = token;
    if (auth == null || auth.isEmpty) return false;
    try {
      final avatarPathForApi = (avatarPath != null &&
              (avatarPath!.startsWith('http://') ||
                  avatarPath!.startsWith('https://')))
          ? avatarPath
          : null;

      final updated = await updateMyProfile(
        token: auth,
        displayName: displayName,
        avatarBase64: includeAvatarData ? avatarBase64 : null,
        avatarPath: includeAvatarData ? avatarPathForApi : null,
        themeId: includeThemeData ? themeId : null,
        frameId: includeThemeData ? frameId : null,
        cardId: includeThemeData ? cardId : null,
        includeThemeId: includeThemeData,
        includeFrameId: includeThemeData,
        includeCardId: includeThemeData,
      );
      if (updated == null) return false;

      String? asNullableString(dynamic value) {
        if (value == null) return null;
        final s = value.toString().trim();
        return s.isEmpty ? null : s;
      }

      userId = asNullableString(updated['id']) ?? userId;
      publicId = asNullableString(updated['publicId']) ?? publicId;
      username = asNullableString(updated['username']) ?? username;
      displayName = asNullableString(updated['displayName']) ?? displayName;
      name = displayName ?? name;
      themeId = asNullableString(updated['themeId']) ?? themeId;
      frameId = asNullableString(updated['frameId']) ?? frameId;
      cardId = asNullableString(updated['cardId']) ?? cardId;
      avatarBase64 = asNullableString(updated['avatarBase64']) ?? avatarBase64;
      avatarPath = asNullableString(updated['avatarPath']) ?? avatarPath;

      final profileSnapshot = <String, dynamic>{
        if (userId != null && userId!.isNotEmpty) 'id': userId,
        if (publicId != null && publicId!.isNotEmpty) 'publicId': publicId,
        if (username != null) 'username': username,
        if (displayName != null && displayName!.isNotEmpty)
          'displayName': displayName,
        if (avatarBase64 != null && avatarBase64!.isNotEmpty)
          'avatarBase64': avatarBase64,
        if (avatarPath != null && avatarPath!.isNotEmpty)
          'avatarPath': avatarPath,
        if (themeId != null && themeId!.isNotEmpty) 'themeId': themeId,
        if (frameId != null && frameId!.isNotEmpty) 'frameId': frameId,
        if (cardId != null && cardId!.isNotEmpty) 'cardId': cardId,
      };
      if (profileSnapshot.isNotEmpty) {
        if (userId != null && userId!.isNotEmpty) {
          userProfiles[userId!] = Map<String, dynamic>.from(profileSnapshot);
        }
        if (publicId != null && publicId!.isNotEmpty) {
          userProfiles[publicId!] = Map<String, dynamic>.from(profileSnapshot);
        }
      }

      await _save();
      notifyListeners();
      return true;
    } catch (_) {
      // ignore backend sync errors and keep local profile state
      return false;
    }
  }

  Future<void> refreshSessionFromServer({
    bool force = false,
    Duration minInterval = const Duration(seconds: 12),
  }) async {
    final auth = token;
    if (auth == null || auth.isEmpty) return;
    if (_refreshingSession) return;

    final now = DateTime.now();
    if (!force &&
        _lastSessionRefreshAt != null &&
        now.difference(_lastSessionRefreshAt!) < minInterval) {
      return;
    }

    _refreshingSession = true;
    try {
      final refreshed = await refreshAuthSession(token: auth);
      if (token != auth) return;
      final refreshedData = refreshed.data ?? <String, dynamic>{};
      final refreshedToken = refreshedData['token'] as String?;
      final refreshedUser = refreshedData['user'] as Map<String, dynamic>?;
      if (refreshed.ok && refreshedToken != null && refreshedUser != null) {
        _lastSessionRefreshAt = DateTime.now();
        await setAuthFromBackend(token: refreshedToken, user: refreshedUser);
        return;
      }

      final me = await getMyProfile(token: auth);
      if (token != auth) return;
      _lastSessionRefreshAt = DateTime.now();

      // Keep users logged in unless token is definitely invalid.
      if (me.data == null) {
        if (me.statusCode == 401 || me.statusCode == 403) {
          await clearAuth();
        }
        return;
      }

      String? asNullableString(dynamic value) {
        if (value == null) return null;
        final s = value.toString().trim();
        return s.isEmpty ? null : s;
      }

      final data = me.data!;
      userId = asNullableString(data['id']) ?? userId;
      publicId = asNullableString(data['publicId']) ?? publicId;
      username = asNullableString(data['username']) ?? username;
      displayName = asNullableString(data['displayName']) ?? displayName;
      email = asNullableString(data['email']) ?? email;
      avatarBase64 = asNullableString(data['avatarBase64']) ?? avatarBase64;
      avatarPath = asNullableString(data['avatarPath']) ?? avatarPath;
      themeId = asNullableString(data['themeId']) ?? themeId;
      frameId = asNullableString(data['frameId']) ?? frameId;
      cardId = asNullableString(data['cardId']) ?? cardId;
      permanentScore =
          (data['permanentScore'] as num?)?.toInt() ?? permanentScore;
      creditPoints = (data['creditPoints'] as num?)?.toInt() ?? creditPoints;
      creditBalance = (data['creditBalance'] as num?)?.toInt() ?? creditBalance;
      final rawVipUntil = (data['vipUntil'] ?? '').toString().trim();
      vipUntil =
          rawVipUntil.isEmpty ? vipUntil : DateTime.tryParse(rawVipUntil);
      name = displayName ?? name;

      final gp = data['gamePearls'];
      if (gp is Map) {
        gamePearls =
            gp.map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0));
      }
      _applyBadges(data);
      _applyPlayedGames(data);

      final profileSnapshot = <String, dynamic>{
        if (userId != null && userId!.isNotEmpty) 'id': userId,
        if (publicId != null && publicId!.isNotEmpty) 'publicId': publicId,
        if (username != null) 'username': username,
        if (displayName != null && displayName!.isNotEmpty)
          'displayName': displayName,
        if (avatarBase64 != null && avatarBase64!.isNotEmpty)
          'avatarBase64': avatarBase64,
        if (avatarPath != null && avatarPath!.isNotEmpty)
          'avatarPath': avatarPath,
        if (themeId != null && themeId!.isNotEmpty) 'themeId': themeId,
        if (frameId != null && frameId!.isNotEmpty) 'frameId': frameId,
        if (cardId != null && cardId!.isNotEmpty) 'cardId': cardId,
      };
      if (profileSnapshot.isNotEmpty) {
        if (userId != null && userId!.isNotEmpty) {
          userProfiles[userId!] = Map<String, dynamic>.from(profileSnapshot);
        }
        if (publicId != null && publicId!.isNotEmpty) {
          userProfiles[publicId!] = Map<String, dynamic>.from(profileSnapshot);
        }
      }

      await _save();
      unawaited(OneSignalBridge.syncSignedInUser(userId));
      unawaited(refreshServerNotifications());
      notifyListeners();
    } catch (_) {
      // ignore temporary network failures; keep local session alive.
    } finally {
      _refreshingSession = false;
    }
  }

  Future<void> clearAuth() async {
    _refreshingSession = false;
    _lastSessionRefreshAt = null;
    token = null;
    userId = null;
    publicId = null;
    username = null;
    displayName = null;
    email = null;
    creditPoints = null;
    creditBalance = null;
    vipUntil = null;
    permanentScore = null;

    earnedRewardIds = {};
    challengeRewards = [];
    if (themeId?.startsWith('reward_') ?? false) themeId = null;
    if (frameId?.startsWith('reward_') ?? false) frameId = null;
    if (cardId?.startsWith('reward_') ?? false) cardId = null;
    roomCode = null;
    selectedCategory = null;
    selectedGame = null;
    // Keep dewanyah ownership/managed boards so they remain visible after logout
    // ownedDewanyahs = <Map<String, dynamic>>[];
    // managedBoards = <Map<String, dynamic>>[];
    gamePearls = <String, int>{};
    gameBadgeProgress = <String, int>{};
    phoneVerifiedAt = null;
    phoneVerificationDueAt = null;
    pearlsResetMonth = null;
    badges = <Map<String, dynamic>>[];
    badgeCounts = <String, int>{};
    bestBadge = null;
    playedGameIds = <String>{};
    notifications = <AppNotificationEntry>[];
    _timelineNotificationsSeenAt = null;
    _serverNotificationsSyncedAt = null;
    _notificationsClearedAt = null;
    _badgesSnapshotInitialized = false;
    // Keep one-time guidance flags across logouts so onboarding prompts
    // don't keep re-appearing for the same device user.
    soundMuted = null;
    profilePrivate = null;
    biometricEnabled = false;
    timeline.clear();
    userStats.clear();
    userProfiles.clear();
    _stats.clear();
    joinedDewanyahIds.clear();
    unawaited(OneSignalBridge.onSignedOut());

    await _save();
    notifyListeners();
  }

  /// ------------------------------
  /// Small setters used by ProfilePage
  /// ------------------------------
  void setBio(String v) {
    bio50 = v.trim();
    _save();
    notifyListeners();
  }

  void setSponsorCode(String? code) {
    activeSponsorCode =
        (code == null || code.trim().isEmpty) ? null : code.trim();
    _save();
    notifyListeners();
  }

  void setLanguage(String langCode) {
    language = langCode;
    _save();
    notifyListeners();
  }

  void setSoundMuted(bool muted) {
    soundMuted = muted;
    _save();
    notifyListeners();
  }

  void markRulesPromptSeen() {
    rulesPromptSeen = true;
    _save();
    notifyListeners();
  }

  void markTutorialSeen() {
    tutorialSeen = true;
    _save();
    notifyListeners();
  }

  void setProfilePrivate(bool v) {
    profilePrivate = v;
    _save();
    notifyListeners();
  }

  void setBiometricEnabled(bool v) {
    biometricEnabled = v;
    _save();
    notifyListeners();
  }

  void setSelectedGame(String? game, {String? category}) {
    if (category != null) selectedCategory = category;
    selectedGame = game;
    _save();
    notifyListeners();
  }

  void setRoomCode(String? code) {
    roomCode = (code == null || code.trim().isEmpty) ? null : code.trim();
    _save();
    notifyListeners();
  }

  /// ------------------------------
  /// Monthly pearls per game (reset to 5 each month)
  /// ------------------------------
  Future<void> _resetPearlsIfNeeded() async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 3));
    final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    if (pearlsResetMonth != ym || gamePearls.isEmpty) {
      _seedMonthlyPearls();
      pearlsResetMonth = ym;
      await _save();
      return;
    }
    if (_seedMissingGamePearls()) {
      await _save();
    }
  }

  void _ensurePearlsCurrent() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 3));
    final ym = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    if (pearlsResetMonth != ym || gamePearls.isEmpty) {
      _seedMonthlyPearls();
      pearlsResetMonth = ym;
      // ignore: discarded_futures
      _save();
    } else if (_seedMissingGamePearls()) {
      // ignore: discarded_futures
      _save();
    }
  }

  void _seedMonthlyPearls() {
    // Reset only the spendable monthly balance. Earned rank progress survives.
    gameBadgeProgress = {
      for (final g in _allKnownGames())
        g: math.max(
            (gameBadgeProgress[g] ?? 5) >= 10 ? gameBadgeProgress[g]! : 5,
            (gamePearls[g] ?? 5) >= 10 ? gamePearls[g]! : 5),
    };
    gamePearls = {for (final g in _allKnownGames()) g: 5};
  }

  /// Display progress never funds a room stake; pearlsForGame stays seasonal.
  int displayPearlsForGame(String gameId) {
    final monthly = pearlsForGame(gameId);
    final progress = gameBadgeProgress[gameId] ?? 5;
    return math.max(monthly, progress >= 10 ? progress : 5);
  }

  bool _seedMissingGamePearls() {
    bool changed = false;
    for (final g in _allKnownGames()) {
      if (!gamePearls.containsKey(g)) {
        gamePearls[g] = 5;
        changed = true;
      }
      if (!gameBadgeProgress.containsKey(g)) {
        gameBadgeProgress[g] = gamePearls[g] ?? 5;
        changed = true;
      }
    }
    return changed;
  }

  Iterable<String> _allKnownGames() {
    final set = <String>{};
    for (final entry in games.entries) {
      set.addAll(entry.value);
    }
    if (selectedGame != null && selectedGame!.isNotEmpty) {
      set.add(selectedGame!);
    }
    return set.where((g) => g.trim().isNotEmpty);
  }

  int pearlsForGame(String gameId) {
    if (gameId.trim().isEmpty) return 0;
    _ensurePearlsCurrent();
    return gamePearls[gameId] ?? 5;
  }

  int badgeProgressForGame(String gameId) {
    if (gameId.trim().isEmpty) return 0;
    _ensurePearlsCurrent();
    return gameBadgeProgress[gameId] ?? gamePearls[gameId] ?? 5;
  }

  bool spendPearlForGame(String gameId) {
    _ensurePearlsCurrent();
    final current = gamePearls[gameId] ?? 0;
    if (current <= 0) return false;
    gamePearls[gameId] = current - 1;
    // ignore: discarded_futures
    _save();
    notifyListeners();
    return true;
  }

  void grantPearlsForGame(String gameId, int amount) {
    _ensurePearlsCurrent();
    final cur = gamePearls[gameId] ?? 0;
    gamePearls[gameId] = (cur + amount).clamp(0, 9999);
    // ignore: discarded_futures
    _save();
    notifyListeners();
  }

  /// Called when a user applies to open a new dewanyah leaderboard.
  Future<void> addDewanyahRequest({
    required String name,
    required String contact,
    String? gameId,
    String? note,
    int? prizeAmount,
    double? anchorLat,
    double? anchorLng,
    bool? requireApproval,
    bool? locationLock,
    int? radiusMeters,
  }) async {
    try {
      if (token != null && token!.isNotEmpty) {
        await ApiDewanyah.createRequest(
          name: name,
          contact: contact,
          gameId: gameId,
          note: note,
          prizeAmount: prizeAmount,
          anchorLat: anchorLat,
          anchorLng: anchorLng,
          requireApproval: requireApproval,
          locationLock: locationLock,
          radiusMeters: radiusMeters,
          token: token,
        );
      }
    } catch (_) {
      // fallback to local-only storing
    }

    ownedDewanyahs.insert(0, {
      'name': name,
      'contact': contact,
      'gameId': gameId,
      'note': note,
      'prizeAmount': prizeAmount ?? 50,
      'anchorLat': anchorLat,
      'anchorLng': anchorLng,
      'locationLock': locationLock ?? false,
      'radiusMeters': radiusMeters,
      'status': 'pending',
      'createdAt': DateTime.now().toIso8601String(),
      'ownerId': userId,
      'ownerName': displayName ?? name,
      'startingPearls': 5,
    });
    await _save();
    notifyListeners();
  }

  Future<void> pruneResolvedOwnedDewanyahRequests(
    List<Map<String, dynamic>> serverDewanyahs,
  ) async {
    if (ownedDewanyahs.isEmpty || serverDewanyahs.isEmpty) return;

    String normalize(String? value) {
      return (value ?? '').trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    }

    final myUserId = (userId ?? '').trim();
    final myDisplay = normalize(displayName ?? name);
    var changed = false;

    bool hasApprovedMatch(Map<String, dynamic> local) {
      final localStatus = (local['status'] ?? '').toString().trim();
      if (localStatus != 'pending') return false;

      final localName =
          normalize((local['name'] ?? local['title'] ?? '').toString());
      if (localName.isEmpty) return false;

      return serverDewanyahs.any((server) {
        final serverId = (server['id'] ?? '').toString().trim();
        if (serverId.isEmpty) return false;

        final serverName = normalize(
          (server['name'] ?? server['title'] ?? '').toString(),
        );
        if (serverName != localName) return false;

        final serverOwnerId =
            ((server['ownerUserId'] ?? server['ownerId']) ?? '')
                .toString()
                .trim();
        if (myUserId.isNotEmpty && serverOwnerId.isNotEmpty) {
          return serverOwnerId == myUserId;
        }

        final serverOwnerName = normalize(
          (server['ownerName'] ?? server['owner'] ?? '').toString(),
        );
        return myDisplay.isNotEmpty &&
            serverOwnerName.isNotEmpty &&
            serverOwnerName == myDisplay;
      });
    }

    final next = <Map<String, dynamic>>[];
    for (final item in ownedDewanyahs) {
      final keep = !hasApprovedMatch(item);
      if (!keep) changed = true;
      if (keep) next.add(item);
    }

    if (!changed) return;
    ownedDewanyahs = next;
    await _save();
    notifyListeners();
  }

  Future<void> addManagedBoard({
    required String title,
    required String type, // sponsor or dewanyah
    String? sponsorCode,
    String? dewanyahName,
    String? primaryColor,
    String? accentColor,
    String? imageUrl,
  }) async {
    managedBoards.add({
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'title': title,
      'type': type,
      'sponsorCode': sponsorCode,
      'dewanyahName': dewanyahName,
      'primaryColor': primaryColor,
      'accentColor': accentColor,
      'imageUrl': imageUrl,
      'ownerId': userId,
      'ownerName': displayName ?? name,
    });
    await _save();
    notifyListeners();
  }

  void addJoinedDewanyah(String dewanyahId) {
    if (dewanyahId.isEmpty) return;
    joinedDewanyahIds.add(dewanyahId);
    _save();
    notifyListeners();
  }

  void removeJoinedDewanyah(String dewanyahId) {
    if (dewanyahId.isEmpty) return;
    joinedDewanyahIds.remove(dewanyahId);
    _save();
    notifyListeners();
  }

  Future<void> updateManagedBoardTheme({
    required String id,
    String? primaryColor,
    String? accentColor,
    String? imageUrl,
  }) async {
    for (final b in managedBoards) {
      if (b['id'] == id) {
        if (primaryColor != null) b['primaryColor'] = primaryColor;
        if (accentColor != null) b['accentColor'] = accentColor;
        if (imageUrl != null) b['imageUrl'] = imageUrl;
        break;
      }
    }
    await _save();
    notifyListeners();
  }

  /// ------------------------------
  /// LeaderboardPage + PlayerProfilePage helpers (local)
  /// ------------------------------
  PlayerProfile? profile(String playerName) => _profiles[playerName];

  int pointsOf(String playerName, String game) =>
      _stats[_key(playerName, game)]?.points ?? 0;
  Map<String, dynamic>? _serverGameResults(String playerName) {
    if (userId == null || (playerName != displayName && playerName != name)) {
      return null;
    }
    final snapshot = userStats[userId];
    if (snapshot?['userId'] != userId || snapshot?['gameStats'] is! Map) {
      return null;
    }
    return Map<String, dynamic>.from(snapshot!['gameStats'] as Map);
  }

  bool get hasServerGameResults =>
      _serverGameResults(displayName ?? name ?? '') != null;

  Set<String> get recordedGameIds =>
      _serverGameResults(displayName ?? name ?? '')?.keys.toSet() ?? {};

  int winsOf(String playerName, String game) =>
      _gameResult(playerName, game, 'wins');
  int lossesOf(String playerName, String game) =>
      _gameResult(playerName, game, 'losses');

  int _gameResult(String playerName, String game, String field) {
    final remote = _serverGameResults(playerName);
    if (remote != null) {
      final row = remote[game];
      return row is Map ? (row[field] as num?)?.toInt() ?? 0 : 0;
    }
    final local = _stats[_key(playerName, game)];
    return field == 'wins' ? local?.wins ?? 0 : local?.losses ?? 0;
  }

  int totalGamesPlayed(String playerName) {
    final remote = _serverGameResults(playerName);
    if (remote != null) {
      return remote.keys.fold(
          0,
          (total, game) =>
              total + winsOf(playerName, game) + lossesOf(playerName, game));
    }
    var total = 0;
    _stats.forEach((k, v) {
      if (k.startsWith('$playerName|')) {
        total += v.wins + v.losses;
      }
    });
    return total;
  }

  /// streak الحالية (عدد الانتصارات المتتالية الأخيرة) للاعب في لعبة معيّنة
  int streakOf(String playerName, String game) {
    final matches = timeline
        .where((t) =>
            t.game == game &&
            (t.winner == playerName || t.losers.contains(playerName)))
        .toList()
      ..sort((a, b) => a.ts.compareTo(b.ts)); // قديم -> جديد
    int streak = 0;
    for (var i = matches.length - 1; i >= 0; i--) {
      final t = matches[i];
      if (t.winner == playerName) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  List<TimelineEntry> userMatches(String playerName) => timeline.where((t) {
        if (t.winner == playerName ||
            t.winners.contains(playerName) ||
            t.losers.contains(playerName)) {
          return true;
        }
        final meta = t.meta ?? const <String, dynamic>{};
        if (meta['userId'] == playerName) return true;
        for (final key in [
          'winners',
          'losers',
          'winnerIds',
          'loserIds',
          'winnerUserIds',
          'loserUserIds'
        ]) {
          final ids = meta[key];
          if (ids is List && ids.any((id) => id.toString() == playerName)) {
            return true;
          }
        }
        return false;
      }).toList();

  /// This is used by your old LeaderboardPage:
  /// `FutureBuilder(future: app.getLeaderboard(selectedGame))`
  Future<List<LBRow>> getLeaderboard(String? game) async {
    final g = (game ?? '').trim();
    if (g.isEmpty) return const <LBRow>[];

    final rows = <LBRow>[];
    final seen = <String>{};

    // collect anyone who appeared in timeline for this game
    for (final t in timeline.where((e) => e.game == g)) {
      seen.add(t.winner);
      for (final l in t.losers) {
        seen.add(l);
      }
    }

    for (final name in seen) {
      final s = _stats[_key(name, g)] ?? _LocalStats();
      rows.add(LBRow(name: name, pts: s.points, w: s.wins, l: s.losses));
    }

    // sort: points desc, wins desc
    rows.sort((a, b) {
      final p = b.pts.compareTo(a.pts);
      if (p != 0) return p;
      return b.w.compareTo(a.w);
    });

    return rows;
  }

  /// Call this if you want to record a match locally (optional).
  Future<void> addLocalMatch({
    required String game,
    required String roomCode,
    required String winner,
    required List<String> losers,
    DateTime? ts,
  }) async {
    final when = ts ?? DateTime.now();
    final beforeLevel = levelForGame(winner, game);

    timeline.add(TimelineEntry(
      kind: 'match',
      game: game,
      roomCode: roomCode,
      winner: winner,
      losers: losers,
      ts: when,
    ));

    // update stats: winner +1 point, losers -1 (simple)
    final wKey = _key(winner, game);
    _stats[wKey] = (_stats[wKey] ?? _LocalStats())
      ..wins += 1
      ..points += 1;

    for (final lo in losers) {
      final lKey = _key(lo, game);
      _stats[lKey] = (_stats[lKey] ?? _LocalStats())
        ..losses += 1
        ..points -= 1;
    }

    final afterLevel = levelForGame(winner, game);
    if (afterLevel.name != beforeLevel.name) {
      timeline.add(TimelineEntry(
        kind: 'level_up',
        game: game,
        roomCode: roomCode,
        winner: winner,
        losers: losers,
        ts: when,
        meta: {'from': beforeLevel.name, 'to': afterLevel.name},
      ));
    }

    await _save();
    notifyListeners();
  }

  /// Fetch timeline from server and store locally (requires auth token).
  /// By default we fetch all games so profile achievements can use full results.
  Future<void> syncTimelineFromServer(
      {String? gameId, bool global = true}) async {
    if (token == null || token!.isEmpty) return;
    try {
      List<String> asStrings(dynamic v) {
        if (v is List) {
          return v
              .map((x) => x.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList();
        }
        if (v == null) return const [];
        final s = v.toString().trim();
        if (s.isEmpty) return const [];
        return [s];
      }

      List<String> uniqueStrings(Iterable<String> values) {
        final out = <String>[];
        final seen = <String>{};
        for (final raw in values) {
          final s = raw.trim();
          if (s.isEmpty) continue;
          if (seen.add(s)) out.add(s);
        }
        return out;
      }

      bool looksLikeUserId(String v) {
        final s = v.trim();
        if (s.isEmpty) return false;
        final uuid = RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
        );
        final cuid = RegExp(r'^c[a-z0-9]{8,}$');
        return uuid.hasMatch(s) || cuid.hasMatch(s);
      }

      Map<String, dynamic> metaOf(Map<String, dynamic> e) {
        final m = e['meta'];
        if (m is Map) return Map<String, dynamic>.from(m);
        return const <String, dynamic>{};
      }

      final userNameById = <String, String>{};
      void cacheProfile(Map<String, dynamic> u) {
        final id = (u['id'] ?? '').toString().trim();
        final pub = (u['publicId'] ?? '').toString().trim();
        final dn = (u['displayName'] ?? '').toString().trim();

        if (id.isNotEmpty) userProfiles[id] = Map<String, dynamic>.from(u);
        if (pub.isNotEmpty) userProfiles[pub] = Map<String, dynamic>.from(u);

        if (dn.isNotEmpty) {
          if (id.isNotEmpty) userNameById[id] = dn;
          if (pub.isNotEmpty) userNameById[pub] = dn;
        }
      }

      String resolveUserLabel(String raw) {
        final s = raw.trim();
        if (s.isEmpty) return '';
        final mapped = userNameById[s];
        if (mapped != null && mapped.isNotEmpty) return mapped;
        return s;
      }

      for (final p in userProfiles.values) {
        cacheProfile(Map<String, dynamic>.from(p));
      }

      final list = await ApiTimeline.list(
        token: token,
        limit: 200,
        gameId: gameId,
        global: global,
      );

      // جمع كل المعرفات (فائزين + خاسرين) لنجلب الأسماء مرة واحدة
      final ids = <String>{};
      void addMaybeIds(Iterable<String> values) {
        for (final v in values) {
          if (looksLikeUserId(v)) ids.add(v);
        }
      }

      for (final e in list) {
        final meta = metaOf(e);
        addMaybeIds(asStrings(e['winners']));
        addMaybeIds(asStrings(e['losers']));
        addMaybeIds(asStrings(meta['winners']));
        addMaybeIds(asStrings(meta['losers']));
        addMaybeIds(asStrings(e['userId']));
      }
      // إذا API يسمح بجلب متعدد /users?ids=...
      if (ids.isNotEmpty) {
        try {
          final fetched =
              await ApiUsers.getMany(ids: ids.toList(), token: token);
          for (final u in fetched) {
            cacheProfile(Map<String, dynamic>.from(u));
          }
        } catch (_) {
          // تجاهل لو فشل
        }

        // Fallback if batch endpoint is unavailable: resolve unresolved ids one-by-one.
        final unresolved =
            ids.where((id) => !userNameById.containsKey(id)).take(12).toList();
        if (unresolved.isNotEmpty) {
          await Future.wait(
            unresolved.map((id) async {
              try {
                final results = await searchUsers(id, token: token);
                if (results.isEmpty) return;
                Map<String, dynamic>? exact;
                for (final r in results) {
                  final rid = (r['id'] ?? '').toString();
                  final rpub = (r['publicId'] ?? '').toString();
                  if (rid == id || rpub == id) {
                    exact = r;
                    break;
                  }
                }
                final picked = exact ?? results.first;
                cacheProfile(Map<String, dynamic>.from(picked));
              } catch (_) {
                // ignore per-id lookup errors
              }
            }),
          );
        }
      }

      timeline
        ..clear()
        ..addAll(list.map((e) {
          final meta = metaOf(e);
          final kind = (e['kind'] ?? 'match').toString();

          final winnersIds = uniqueStrings([
            ...asStrings(e['winners']),
            ...asStrings(meta['winners']),
            ...asStrings(meta['winnerIds']),
            ...asStrings(meta['winnerUserIds']),
            ...asStrings(meta['winnerId']),
            ...asStrings(meta['winnerUserId']),
          ]);

          final winnersNames = uniqueStrings([
            ...asStrings(e['winnersNames']),
            ...asStrings(e['winnerNames']),
            ...asStrings(meta['winnersNames']),
            ...asStrings(meta['winnerNames']),
            ...asStrings(meta['winnersDisplay']),
            ...asStrings(meta['winnerDisplay']),
            ...asStrings(e['winnerName']),
            ...asStrings(e['winner']),
            ...asStrings(meta['winnerName']),
            ...asStrings(meta['winner']),
          ]);

          final losersIds = uniqueStrings([
            ...asStrings(e['losers']),
            ...asStrings(meta['losers']),
            ...asStrings(meta['losersIds']),
            ...asStrings(meta['loserIds']),
            ...asStrings(meta['loserUserIds']),
            ...asStrings(meta['loserUserId']),
          ]);

          final losersNames = uniqueStrings([
            ...asStrings(e['losersNames']),
            ...asStrings(e['loserNames']),
            ...asStrings(meta['losersNames']),
            ...asStrings(meta['loserNames']),
            ...asStrings(meta['losersDisplay']),
            ...asStrings(meta['loserDisplay']),
          ]);

          final winnerCandidates = uniqueStrings([
            ...winnersNames,
            ...winnersIds,
            ...asStrings(e['winnerName']),
            ...asStrings(e['winner']),
          ]);
          var winnerResolved =
              winnerCandidates.isNotEmpty ? winnerCandidates.first : '';

          // Legacy fallback: old APIs may only provide userId on MATCH_WIN.
          if (winnerResolved.isEmpty &&
              kind.toUpperCase() == 'MATCH_WIN' &&
              asStrings(e['userId']).isNotEmpty) {
            winnerResolved = asStrings(e['userId']).first;
          }
          winnerResolved = resolveUserLabel(winnerResolved);

          final winnersForUi =
              (winnersNames.isNotEmpty ? winnersNames : winnersIds)
                  .map(resolveUserLabel)
                  .toList();
          final losersForUi = (losersNames.isNotEmpty ? losersNames : losersIds)
              .map(resolveUserLabel)
              .toList();

          return TimelineEntry(
            kind: kind,
            game: (e['gameId'] ?? e['game'] ?? meta['gameId'] ?? '').toString(),
            roomCode: (e['roomCode'] ?? '').toString(),
            winner: winnerResolved,
            winners: winnersForUi,
            losers: losersForUi,
            ts: DateTime.tryParse((e['ts'] ?? '').toString()) ?? DateTime.now(),
            meta: meta.isNotEmpty ? meta : null,
          );
        }));
      _recordTimelineNotifications();
      await _save();
      notifyListeners();
    } catch (_) {
      // ignore failures
    }
  }

  void _recordTimelineNotifications() {
    if (timeline.isEmpty) return;
    final newest = timeline
        .map((entry) => entry.ts)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final seenAt = _timelineNotificationsSeenAt;
    if (seenAt == null) {
      _timelineNotificationsSeenAt = newest;
      return;
    }

    final myId = (userId ?? '').trim();
    final myName = (displayName ?? name ?? '').trim();
    final events = timeline.where((entry) => entry.ts.isAfter(seenAt)).toList()
      ..sort((a, b) => a.ts.compareTo(b.ts));

    for (final entry in events) {
      final kind = entry.kind.trim().toUpperCase();
      final isMatch = kind == 'MATCH' ||
          kind == 'MATCH_WIN' ||
          kind == 'MATCH_LOSS' ||
          kind == 'MATCH_FINISHED';
      if (!isMatch) continue;

      final meta = entry.meta ?? const <String, dynamic>{};
      final winners = _stringsFrom(meta['winners'])
        ..addAll(entry.winners)
        ..add(entry.winner);
      final losers = _stringsFrom(meta['losers'])..addAll(entry.losers);
      final won = _containsMe(winners, myId, myName);
      final lost = _containsMe(losers, myId, myName);
      if (!won && !lost) continue;

      final gameName = gameLabel(entry.game);
      addNotification(
        id: 'match-result:${entry.roomCode}:${entry.game}:${entry.ts.toIso8601String()}:${won ? 'win' : 'loss'}',
        type: won ? 'win' : 'loss',
        title: won ? 'فوز جديد' : 'نتيجة مباراة',
        body: won
            ? 'فزت في $gameName وزادت لآلئك.'
            : 'انتهت مباراة $gameName وانخصمت لؤلؤة.',
        createdAt: entry.ts,
        data: {
          'gameId': entry.game,
          'roomCode': entry.roomCode,
          'outcome': won ? 'win' : 'loss',
        },
      );
    }

    _timelineNotificationsSeenAt = newest;
  }

  List<String> _stringsFrom(dynamic value) {
    if (value is List) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }
    if (value == null) return <String>[];
    final text = value.toString().trim();
    return text.isEmpty ? <String>[] : <String>[text];
  }

  bool _containsMe(Iterable<String> values, String myId, String myName) {
    for (final raw in values) {
      final value = raw.trim();
      if (value.isEmpty) continue;
      if (myId.isNotEmpty && value == myId) return true;
      if (myName.isNotEmpty && value == myName) return true;
    }
    return false;
  }

  /// Used by ProfilePage for ring label
  GameLevel levelForGame(String playerName, String game) {
    final w = winsOf(playerName, game);
    // simple tier names to match your vibe
    if (w >= 30) return const GameLevel(name: 'أحسن واحد', fill01: 1.0);
    if (w >= 20) return const GameLevel(name: 'أسطوري', fill01: 0.82);
    if (w >= 15) return const GameLevel(name: 'محترف', fill01: 0.65);
    if (w >= 10) return const GameLevel(name: 'زين', fill01: 0.45);
    if (w >= 5) return const GameLevel(name: 'عليمي', fill01: 0.28);
    return const GameLevel(name: 'بدايات', fill01: 0.12);
  }

  String _key(String playerName, String game) => '$playerName|$game';
}

/// ------------------------------
/// Data models used by your pages
/// ------------------------------

class LBRow {
  final String name;
  final int pts;
  final int w;
  final int l;
  const LBRow({
    required this.name,
    required this.pts,
    required this.w,
    required this.l,
  });
}

class TimelineEntry {
  final String kind; // match | level_up | other
  final String game;
  final String roomCode;
  final String winner;
  final List<String> winners;
  final List<String> losers;
  final DateTime ts;
  final Map<String, dynamic>? meta;

  const TimelineEntry({
    this.kind = 'match',
    required this.game,
    required this.roomCode,
    required this.winner,
    this.winners = const [],
    required this.losers,
    required this.ts,
    this.meta,
  });
}

class AppNotificationEntry {
  final String id;
  final String type;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;
  final Map<String, dynamic> data;

  const AppNotificationEntry({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.read = false,
    this.data = const <String, dynamic>{},
  });

  factory AppNotificationEntry.fromJson(Map<String, dynamic> json) {
    return AppNotificationEntry(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'info').toString(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      read: json['read'] == true,
      data: json['data'] is Map
          ? Map<String, dynamic>.from(json['data'] as Map)
          : const <String, dynamic>{},
    );
  }

  AppNotificationEntry copyWith({bool? read}) {
    return AppNotificationEntry(
      id: id,
      type: type,
      title: title,
      body: body,
      createdAt: createdAt,
      read: read ?? this.read,
      data: data,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        'read': read,
        if (data.isNotEmpty) 'data': data,
      };
}

class PlayerProfile {
  final String? phone;
  final String? displayName;
  final String? avatarUrl;
  final String? avatarBase64;
  final String? themeId;
  const PlayerProfile(
      {this.phone,
      this.displayName,
      this.avatarUrl,
      this.avatarBase64,
      this.themeId});
}

class GameLevel {
  final String name;
  final double fill01;
  const GameLevel({required this.name, required this.fill01});
}

class _LocalStats {
  int points = 0;
  int wins = 0;
  int losses = 0;
}

/// Optional helper for quick debugging prints without breaking lints.
void debugLog(Object? o) {
  // ignore: avoid_print
  if (kDebugMode) print(o);
}
