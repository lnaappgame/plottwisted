// Réglages : liaison d'un compte Google déjà utilisé sur un autre téléphone, puis restauration de sa copie en ligne
// (relecture 2.2.0 de la sauvegarde). Le faux compte et les états du téléphone : test/support/google_restore_harness.dart.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cine_devinette/services/cloud_sync_service.dart';

import 'support/google_restore_harness.dart';

/// Lundi 21 décembre 2026, 9 h : jour 46 du calendrier de l'énigme du jour.
final _now = DateTime(2026, 12, 21, 9);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('constat 2 : l\'énigme du jour restaurée est rechargée en mémoire', () {
    testWidgets('téléphone neuf : la série, le jour trouvé et le rappel de la copie sont là tout de suite',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final h = RestoreHarness(now: _now);
      // Téléphone A : 12 énigmes du jour d'affilée, celle d'aujourd'hui comprise, rappel à 8 h.
      h.cloud.remote = await phoneADocument(now: _now, dailyDays: 12, reminderHour: 8);
      await h.launch();
      expect((h.daily.currentStreak, h.daily.solvedToday, h.daily.reminderOn), (0, false, false));

      await h.linkGoogle(tester);
      expect(find.text('☁️ Progression restaurée'), findsOneWidget);

      // Sans rechargement, le bandeau disait encore « à jouer aujourd'hui » avec une série de 0.
      expect(h.daily.solvedToday, isTrue);
      expect(h.daily.currentStreak, 12);
      expect(h.daily.streak.best, 12);
      expect((h.daily.reminderAnswered, h.daily.reminderOn, h.daily.reminderHour), (true, true, 8));
      // Le rappel est reposé une fois, d'après l'état restauré (8 h, à partir de demain, série de 12).
      expect(h.reminders.reposed, [(hour: 8, solvedToday: true, streak: 12)]);

      // L'énigme d'aujourd'hui ne se retrouve pas une 2e fois (pas de 2e joker), et la série n'est pas écrasée.
      expect(await h.daily.solve(h.daily.today), isNull);
      // Toucher le réglage du rappel réécrit l'état : c'est bien la série restaurée qui est écrite.
      await h.daily.setReminder(on: true, hour: 12);
      await h.closeRestoreDialog(tester);
      final disk = (await h.save.loadDaily())!;
      expect((disk['streak'] as Map)['best'], 12);
      expect((disk['streak'] as Map)['total'], 12);

      // Mise en arrière-plan : la copie en ligne garde la série de 12.
      await h.background();
      final sentDaily = h.cloud.sent.last['daily'] as Map;
      expect((sentDaily['streak'] as Map)['best'], 12);
      expect((sentDaily['streak'] as Map)['runs'], [35, 46]);
      expect(sentDaily['reminderHour'], 12);
      await h.settle(tester);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('la partie restaurée est aussi rechargée (jokers, énigme en cours)', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final h = RestoreHarness(now: _now);
      h.cloud.remote = await phoneADocument(now: _now, dailyDays: 3);
      await h.launch();
      await h.linkGoogle(tester);
      expect(h.game.revealCount, 7);
      expect(h.game.worldIndex, 3);
      h.game.loadPuzzle();
      expect(h.game.pool.where((t) => t.used), hasLength(1), reason: 'la lettre posée sur l\'autre téléphone');
      expect(h.daily.currentStreak, 3);
      await h.closeRestoreDialog(tester);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('constat 3 : copie sans énigme du jour', () {
    testWidgets('la série de ce téléphone ne passe pas dans le compte restauré, ni dans sa copie en ligne',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final h = RestoreHarness(now: _now);
      // Le compte restauré n'a jamais trouvé d'énigme du jour (ou sa copie vient d'une version d'avant).
      h.cloud.remote = await phoneADocument(now: _now);
      expect(h.cloud.remote!.containsKey('daily'), isFalse);
      await h.launch();
      // Sur ce téléphone, quelqu'un d'autre a une série de 5 jours.
      for (var back = 4; back >= 0; back--) {
        h.now = _now.subtract(Duration(days: back));
        await h.daily.solve(h.daily.today);
      }
      h.now = _now;
      expect(h.daily.currentStreak, 5);

      await h.linkGoogle(tester);
      expect((h.daily.currentStreak, h.daily.streak.totalSolved, h.daily.solvedToday), (0, 0, false));
      expect(await h.save.loadDaily(), isNull);
      await h.closeRestoreDialog(tester);

      await h.background();
      expect(h.cloud.sent.last.containsKey('daily'), isFalse, reason: 'la série de l\'autre joueur ne part pas');
      await h.settle(tester);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('constat 9 : aucune sauvegarde pendant la liaison et la restauration', () {
    testWidgets('mise en arrière-plan pendant la roue d\'attente : la copie du compte n\'est pas écrasée',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final h = RestoreHarness(now: _now);
      final phoneA = await phoneADocument(now: _now, dailyDays: 4);
      h.cloud.remote = phoneA;
      await h.launch();
      // Le joueur quitte l'appli pendant la lecture de la copie (le compte est déjà lié).
      var backgrounded = false;
      h.cloud.duringFetch = () async {
        backgrounded = true;
        expect(h.cloud.restoring, isTrue);
        await h.background();
      };

      await h.linkGoogle(tester);
      expect(backgrounded, isTrue);
      expect(h.cloud.sent, isEmpty, reason: 'la partie neuve de ce téléphone ne part pas');
      expect(identical(h.cloud.remote, phoneA), isTrue);
      expect(h.cloud.restoring, isFalse, reason: 'les sauvegardes repartent une fois les états rechargés');
      expect(h.daily.currentStreak, 4);
      await h.closeRestoreDialog(tester);

      await h.background();
      expect(h.cloud.sent, hasLength(1));
      expect(((h.cloud.sent.single['daily'] as Map)['streak'] as Map)['total'], 4);
      await h.settle(tester);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('compte neuf : sa première sauvegarde part bien', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final h = RestoreHarness(now: _now);
      h.cloud.linkResult = AccountLinkResult.linkedNew;
      await h.launch();
      await h.linkGoogle(tester);
      await tester.pumpAndSettle();
      expect(h.cloud.sent, hasLength(1));
      expect(h.cloud.restoring, isFalse);
      await h.settle(tester);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('choix du compte annulé : les sauvegardes repartent', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final h = RestoreHarness(now: _now);
      h.cloud.linkResult = AccountLinkResult.cancelled;
      await h.launch();
      await h.linkGoogle(tester);
      await tester.pumpAndSettle();
      expect(h.cloud.sent, isEmpty);
      expect(h.cloud.restoring, isFalse);
      await h.settle(tester);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
