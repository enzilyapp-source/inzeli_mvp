import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:inzeli/state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  AppState player() => AppState()
    ..userId = 'test-player'
    ..displayName = 'Mariam'
    ..name = 'Mariam'
    ..soundMuted = true;
  Map<String, dynamic> results() => {
        'userId': 'test-player',
        'wins': 62,
        'losses': 42,
        'gameStats': {
          'جاكارو': {'wins': 40, 'losses': 12},
          'كوت': {'wins': 22, 'losses': 30}
        }
      };
  test(
      'uses recorded results across games and keeps them through rename and reload',
      () async {
    final app = player();
    await app.applyAchievementSnapshot(results());
    expect(app.winsOf('Mariam', 'جاكارو'), 40);
    expect(app.lossesOf('Mariam', 'كوت'), 30);
    expect(app.recordedGameIds, {'جاكارو', 'كوت'});
    app.displayName = 'New name';
    expect(app.winsOf('New name', 'جاكارو'), 40);
    await app.saveState();
    final restored = AppState();
    await restored.load();
    expect(restored.lossesOf('New name', 'كوت'), 30);
    expect(restored.winsOf('New name', 'شطرنج'), 0);
    app.dispose();
    restored.dispose();
  });
  test(
      'does not use another account snapshot after switching accounts or late responses',
      () async {
    final app = player();
    await app.applyAchievementSnapshot(results());
    app.userId = 'second-player';
    await app.applyAchievementSnapshot(results());
    expect(app.hasServerGameResults, false);
    expect(app.winsOf('Mariam', 'جاكارو'), 0);
    app.dispose();
  });
  test(
      'an older server snapshot does not erase cached game results; an empty authoritative result does',
      () async {
    final app = player();
    await app.applyAchievementSnapshot(results());
    await app.applyAchievementSnapshot(
        {'userId': 'test-player', 'wins': 62, 'losses': 42});
    expect(app.winsOf('Mariam', 'كوت'), 22);
    await app.applyAchievementSnapshot(
        {'userId': 'test-player', 'wins': 0, 'losses': 0, 'gameStats': {}});
    expect(app.hasServerGameResults, true);
    expect(app.winsOf('Mariam', 'كوت'), 0);
    expect(app.recordedGameIds, isEmpty);
    app.dispose();
  });
}
