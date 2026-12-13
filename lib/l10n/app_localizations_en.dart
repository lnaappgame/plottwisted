// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Plot Twist(ed)';

  @override
  String get settingsTitle => 'SETTINGS';

  @override
  String get settingsLightMode => '🌗 Light mode';

  @override
  String get settingsPosterHome => '🎞️ Yellow home screen';

  @override
  String get homePosterNames => 'SHERLOCK HOLMES?|THE DUDE?|UNCLE FESTER?';

  @override
  String get settingsSfx => '🔊 Sound effects';

  @override
  String get settingsVibrations => '📳 Vibrations';

  @override
  String get settingsColorblind => '👁️ Colorblind mode';

  @override
  String get settingsDyslexic => '📖 Dyslexia-friendly mode';

  @override
  String get settingsTextSize => '🔎 Text size';

  @override
  String get settingsTextSizeSmall => 'Small';

  @override
  String get settingsTextSizeLarge => 'Large';

  @override
  String get settingsLanguage => '🌐 Language';

  @override
  String get settingsLanguageFrench => 'Français';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsInputMode => '⌨️ Letter input';

  @override
  String get settingsInputTiles => 'Tiles';

  @override
  String get settingsInputAzerty => 'AZERTY';

  @override
  String get settingsInputQwerty => 'QWERTY';

  @override
  String get settingsAdPrivacy => '🔒 Ad privacy options';

  @override
  String get settingsCgu => 'Terms of Use';

  @override
  String get settingsPrivacyPolicy => 'Privacy Policy';

  @override
  String get settingsResetSave => '🗑️ RESET SAVE DATA';

  @override
  String get settingsClose => 'CLOSE';

  @override
  String settingsAccountLinked(String email) {
    return '✅ Account linked: $email';
  }

  @override
  String get settingsAccountLocalOnly =>
      '☁️ Progress saved only on this device';

  @override
  String get settingsSaveWithGoogle => '🔗 Save with Google';

  @override
  String get settingsSaveNow => '🔄 Save now';

  @override
  String get settingsGoogleLinkedSnack =>
      '✅ Google account linked. Your progress is saved.';

  @override
  String get settingsGoogleLinkedNoBackupSnack =>
      'Google account linked, but no backup found.';

  @override
  String get settingsGoogleErrorSnack =>
      '⚠️ Connection failed. Try again later.';

  @override
  String get settingsBackupUpToDateSnack => '✅ Backup up to date.';

  @override
  String get settingsBackupFailedSnack => '⚠️ Backup failed. Try again later.';

  @override
  String get settingsRestoreTitle => '☁️ Progress restored';

  @override
  String get settingsRestoreBody =>
      'Your backup was found: your progress is back!';

  @override
  String get settingsUnderstood => 'GOT IT';

  @override
  String get settingsNoPrivacyNeeded => 'Nothing to configure for your region.';

  @override
  String get settingsResetConfirm1Title => '⚠️ Reset save data?';

  @override
  String get settingsResetConfirm1Body =>
      'All your progress (worlds, levels, jokers) will be lost.';

  @override
  String get settingsResetConfirm1Cta => 'Continue';

  @override
  String get settingsCancel => 'Cancel';

  @override
  String get settingsResetConfirm2Title => '⚠️ Are you sure?';

  @override
  String get settingsResetConfirm2Body =>
      'This action is permanent: the save will be deleted and the game will start over.';

  @override
  String get settingsResetConfirm2Cta => 'Reset';

  @override
  String get settingsDeleteAccount => 'Delete my backup and sign out';

  @override
  String get settingsDeleteAccountTitle => '⚠️ Delete your backup?';

  @override
  String settingsDeleteAccountBody(String email) {
    return 'Your online backup, your account linked to Google ($email), your spot on the leaderboard and your Multiplayer profile will be permanently deleted. The game keeps working normally and your progress stays on this phone.';
  }

  @override
  String get settingsDeleteAccountCta => 'Delete';

  @override
  String get settingsDeleteAccountDoneSnack =>
      '✅ Done: your online backup and your account have been deleted. Your progress stays on this phone.';

  @override
  String get settingsDeleteAccountPartialTitle => 'Account deleted';

  @override
  String get settingsDeleteAccountPartialBody =>
      'Your account has been deleted, but some of your online data couldn\'t be erased. To finish, use the deletion web page.';

  @override
  String get settingsDeleteAccountReauthTitle =>
      '⚠️ Google confirmation needed';

  @override
  String get settingsDeleteAccountReauthBody =>
      'Google needs to confirm it\'s really you before your account can be deleted. Try again and pick the same Google account, or use the deletion web page.';

  @override
  String get settingsDeleteAccountFailedTitle => '⚠️ Deletion failed';

  @override
  String get settingsDeleteAccountFailedBody =>
      'Your account couldn\'t be deleted. Check your connection and try again, or use the deletion web page.';

  @override
  String get settingsDeleteAccountOpenPage => 'Open the web page';

  @override
  String get settingsDeleteDataLink => 'Delete my account and data (web page)';

  @override
  String get commonRulesTitle => 'GAME RULES';

  @override
  String get commonClose => 'CLOSE';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get commonAdUnavailable =>
      'Ad unavailable right now, try again later.';

  @override
  String get commonClear => 'CLEAR';

  @override
  String get commonValidate => 'SUBMIT';

  @override
  String get commonDayAbbr => 'd';

  @override
  String get defiTitle => 'DAILY CHALLENGE';

  @override
  String get defiRule1 =>
      'A different theme (\"topic\") every day, the same for every player.';

  @override
  String get defiRule2 =>
      'All the answer tiles are visible from the start. A dedicated clue is shown for each one, once, in a fixed order.';

  @override
  String get defiRule3 => 'Tap the tile that matches the clue shown.';

  @override
  String get defiRule4 =>
      'Correct answer: the tile disappears, next clue. Wrong answer: +5 seconds penalty, the tile stays, next clue anyway.';

  @override
  String get defiRule5 =>
      'The clock runs from the first \"Start\" until the last clue.';

  @override
  String get defiRule6 =>
      'An ad lets you replay the same challenge (to beat your record) or try another topic you\'ve never played.';

  @override
  String get defiRule7 =>
      'Joker bonuses the first time you play a topic: no mistakes = 1 minor joker; under 30 s (penalties included) = 1 minor, or under 20 s = 1 major instead.';

  @override
  String get defiRewardPerfect => 'No mistakes';

  @override
  String get defiRewardUnder30 => 'Under 30 s';

  @override
  String get defiRewardUnder20 => 'Under 20 s';

  @override
  String get defiRewardsReplay =>
      'No joker bonus when replaying a topic you\'ve already played.';

  @override
  String defiCasesInfo(int count) {
    return '$count answer tiles, $count clues — tap the tile that matches the clue shown.';
  }

  @override
  String defiBestTime(String time) {
    return '⏱️ Your best time: $time';
  }

  @override
  String get defiStart => 'START';

  @override
  String get defiCompleted => '🎉 CHALLENGE COMPLETE!';

  @override
  String get defiBonusLabel => 'Bonus challenge';

  @override
  String get defiTimeReal => 'Actual time';

  @override
  String get defiTimePenalties => 'Penalties';

  @override
  String get defiTimeTotal => 'Total time';

  @override
  String get defiNewRecord => '🏆 New personal record!';

  @override
  String defiBestTimeResult(String time) {
    return '⏱️ Best time: $time';
  }

  @override
  String get defiWatchAdReplay => '🎬 Watch an ad to replay';

  @override
  String get defiWatchAdBonus => '🎬 Watch an ad for another challenge';

  @override
  String get defiMoreComing => 'New puzzles are coming very soon';

  @override
  String get defiBackHome => 'BACK TO HOME';

  @override
  String get enigmeIncomplete => 'Fill in every letter before submitting.';

  @override
  String get enigmeNoAttempts =>
      'No more attempts for today — come back tomorrow or watch an ad.';

  @override
  String enigmeWrong(int n) {
    return 'That\'s not it — $n attempt(s) left today.';
  }

  @override
  String get enigmeAdLetterEarned => '+1 letter revealed!';

  @override
  String get enigmeAdAttemptEarned => '+1 attempt for today!';

  @override
  String get enigmeRule1 =>
      'A new puzzle every week (Monday 00:00 GMT to Sunday 23:59 GMT), the same for every player.';

  @override
  String get enigmeRule2 =>
      'The text is revealed 1 letter per hour, in a shuffled order (not the text\'s own order) — impossible to spot where words start or end before revealing them.';

  @override
  String get enigmeRule3 =>
      'Guess the subject (film, actor or character) with the letter tiles, just like the main game.';

  @override
  String get enigmeRule4 =>
      '1 free attempt per day, plus up to 5 more by watching an ad (1 attempt per ad).';

  @override
  String get enigmeRule5 =>
      'Another ad reveals 1 more letter, up to 5 times per day — independent of attempts.';

  @override
  String get enigmeRule6 => 'No joker can be used during the puzzle.';

  @override
  String get enigmeRewardsHeader => 'REWARDS BY DAY';

  @override
  String enigmeRewardDayLabel(int n) {
    return 'Day $n';
  }

  @override
  String get enigmeReward1 => '1 joker of each type';

  @override
  String get enigmeReward2 => '2 major + 2 minor';

  @override
  String get enigmeReward3 => '2 major + 1 minor';

  @override
  String get enigmeReward4 => '1 major + 2 minor';

  @override
  String get enigmeReward5 => '1 major';

  @override
  String get enigmeReward6 => '2 minor';

  @override
  String get enigmeReward7 => '1 minor';

  @override
  String get enigmeHistoryTitle => 'HISTORY';

  @override
  String get enigmeHistoryExplain =>
      'A week\'s ranking resets to zero the following Monday, but your results stay here.';

  @override
  String get enigmeBestRanking => '🏆 Best ranking';

  @override
  String get enigmeBestTimeLabel => '⏱️ Best time';

  @override
  String get enigmeNoneSolved => 'No puzzle solved yet.';

  @override
  String get enigmeTitle => 'WEEKLY PUZZLE';

  @override
  String get enigmeZoom => 'Enlarge';

  @override
  String enigmeDayOf7(int n) {
    return 'Day $n / 7';
  }

  @override
  String enigmeYear(String value) {
    return 'Year: $value';
  }

  @override
  String enigmeAge(String value) {
    return 'Age: $value';
  }

  @override
  String enigmeNextLetterIn(String countdown) {
    return 'Next letter revealed in $countdown';
  }

  @override
  String enigmeAttemptsLeft(int n) {
    return '$n attempt(s) left today';
  }

  @override
  String get enigmeWatchAdLetter => '🎬 Watch an ad (+1 letter)';

  @override
  String get enigmeWatchAdAttempt => '🎬 Ad (+1 attempt)';

  @override
  String get enigmeComeBackTomorrow => 'Come back tomorrow';

  @override
  String get enigmeTopTenSnack => '🔴 Global top 10%! +1 Red Joker';

  @override
  String get enigmeSolvedTitle => '🎉 SOLVED!';

  @override
  String enigmeFoundIn(String time, int day) {
    return 'Found in $time (day $day)';
  }

  @override
  String enigmeRewardLabel(String labels) {
    return 'Reward: $labels';
  }

  @override
  String get enigmeRankCalculating => '🏆 Calculating ranking…';

  @override
  String get enigmeRankUnavailable => '🏆 Ranking unavailable right now';

  @override
  String enigmeRankingLine(String rank, int total) {
    return '$rank of $total player(s)';
  }

  @override
  String enigmeRewardNextWeek(String reward) {
    return '🎁 Coming next week: $reward';
  }

  @override
  String get enigmeRewardsWhen =>
      'Jokers are handed out the following week, on your first visit to the Weekly Puzzle (final ranking, global top 10% = 1 extra red joker). If you don\'t visit that week, they\'re lost.';

  @override
  String get enigmeBilanTitle => '🏆 LAST WEEK\'S RESULTS';

  @override
  String enigmeBilanCongrats(String classement) {
    return 'Congratulations! You finished $classement.';
  }

  @override
  String enigmeBilanTop(int percent) {
    return 'You\'re in the top $percent% of this week\'s players.';
  }

  @override
  String get enigmeBilanOnlyOne =>
      'You\'re the only player who solved it this week!';

  @override
  String get enigmeBilanAlreadyGranted =>
      'Your jokers were already handed out when you solved it.';

  @override
  String get enigmeBilanMissed =>
      'You didn\'t solve it this time. The answer was:';

  @override
  String get enigmeBilanMissedNext =>
      'No jokers this week… the new puzzle awaits!';

  @override
  String enigmeHistoryTop(int percent) {
    return 'top $percent%';
  }

  @override
  String get enigmeRankUnknown => 'Ranking unavailable';

  @override
  String enigmeWeekOf(String weekId, int day, String duration) {
    return 'Week of $weekId · day $day · $duration';
  }

  @override
  String get gameIncomplete =>
      'Fill in every tile before submitting (even a guess)!';

  @override
  String get gameWrong => 'Not quite... the correct words stay locked in!';

  @override
  String get colorOrange => 'orange';

  @override
  String get colorRed => 'red';

  @override
  String get colorPurple => 'purple';

  @override
  String get gameOrangeIntro1 => 'Actors highlighted in ';

  @override
  String get gameOrangeIntro2 =>
      ' played the same role as the actor you\'re looking for (Ben Affleck played Batman, just like Christian Bale, Michael Keaton, George Clooney, etc...). An orange name can\'t be revealed directly: you first need to turn it ';

  @override
  String get gameOrangeIntro3 =>
      ' using a Red Joker, then use the Actor/Character jokers as usual. The Red Joker is earned via a guaranteed ad (once per level concerned), by finishing in the global top 10% of the weekly puzzle, or in the shop.';

  @override
  String get gameVioletIntro1 => 'If a name is highlighted in ';

  @override
  String get gameVioletIntro2 =>
      ', it\'s a family or close relationship with the actor or character. Example: \"Batman\'s butler\" = Alfred = Michael Caine or Andy Serkis, etc...';

  @override
  String get gameTutorial1 =>
      'Guess the name of the film from the text below. The name shown in 🟢 green is the real character in this film.';

  @override
  String get gameTutorial2 =>
      'This time, the first name is in 🔵 blue: it\'s the name of the real actor who played this role. The second name stays 🟢 green: it\'s the real character in this film.';

  @override
  String get gameTutorial3 =>
      'This time, the first name is in 🔴 red: it\'s not the right character for this film, but a role the same actor played elsewhere. The name in 🟢 green stays the real character in this film.';

  @override
  String get gameDirectorLabel => '🎬 THE DIRECTOR';

  @override
  String get gameUnderstood => 'GOT IT!';

  @override
  String get gameJokerWon => 'JOKER WON';

  @override
  String get gameJokersWon => 'JOKERS WON';

  @override
  String gameWorldDone(String world) {
    return '🏆 World $world complete!';
  }

  @override
  String get gameMinorBonusOffer =>
      '3 tries without finding it... watch a short ad to win a joker?';

  @override
  String get gameWatchAd => '▶ Watch the ad';

  @override
  String get gameNoThanks => 'No thanks';

  @override
  String get gameSkipLater => 'Skip, come back later';

  @override
  String get gameSkipLastLevel =>
      'This is the last level of this world, so it can\'t be saved for later.';

  @override
  String get gameSkipForGood => 'Skip for good';

  @override
  String get gameSkipForGoodConfirm =>
      'Use 1 \"Skip for good\" joker? The level will be solved and its answer revealed.';

  @override
  String get gameSkipForGoodUse => 'USE';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get gameTutorialFinalTransition =>
      'Dear film buff, you look ready to step onto the set — let\'s see if you\'ve learned your lines...';

  @override
  String get gameTutorialComplete =>
      'End of tutorial, now it\'s your turn to play. Camera, rolling..... Action!';

  @override
  String gameWorldCompleteBoth(String world, String major, String minor) {
    return '🏆 World $world complete — Jokers won: $major + $minor!';
  }

  @override
  String gameWorldCompleteMajor(String world, String major) {
    return '🏆 World $world complete — Joker won: $major!';
  }

  @override
  String get gameAllContentComplete =>
      'Dear cinephile, new levels are coming very soon.';

  @override
  String get gameTutorialCategory => 'Tutorial';

  @override
  String get onboardRule1 =>
      'The name in 🟢 green is the real character. Which film is this?';

  @override
  String get onboardRule2 =>
      'The name in 🔵 blue is the real actor in this role. Green is still the real character.';

  @override
  String get onboardRule3 =>
      'The name in 🔴 red is a role the same actor played in another film. Green is still the real character.';

  @override
  String get onboardAlreadyPlayed => 'I\'ve played before';

  @override
  String get onboardDone =>
      'Tutorial complete! The movie map is yours.\n\nA new challenge awaits you every day: come back tomorrow!';

  @override
  String get onboardContinue => 'CONTINUE';

  @override
  String homeStreakDays(int days) {
    return '📅 $days DAY STREAK!';
  }

  @override
  String get homeStreakReward3 => '+1 hint 💡';

  @override
  String get homeStreakReward7 => '+1 red joker 🔴';

  @override
  String get homeStreakReward14 => '+1 of each classic joker';

  @override
  String get homeStreakReward28 =>
      'Full cycle! +3 red jokers and +3 of each classic joker';

  @override
  String get homeGreat => 'AWESOME!';

  @override
  String get homePlay => 'PLAY';

  @override
  String get homeWeeklyPuzzle => '🧩 WEEKLY PUZZLE';

  @override
  String get homeDailyChallenge => '🎯 DAILY CHALLENGE';

  @override
  String get homeMultiplayer => '⚔️ MULTIPLAYER';

  @override
  String get homeShop => '🛒 Shop';

  @override
  String get homeHelp => '❓ How to play';

  @override
  String get homeTagline => 'GUESS THE FILM BEHIND THE PITCH';

  @override
  String get homeChooseAvatar => 'CHOOSE YOUR AVATAR';

  @override
  String get homeYourId => 'YOUR ID';

  @override
  String get homeYourNickname => 'Your nickname';

  @override
  String get jokerReveal => 'REVEAL';

  @override
  String get jokerEliminate => 'ELIMINATE';

  @override
  String get jokerActor => 'ACTOR';

  @override
  String get jokerCharacter => 'CHARACTER';

  @override
  String get jokerHint => 'HINT';

  @override
  String get jokerRevealWord => 'REVEAL A WORD';

  @override
  String get jokerRedCharacter => 'CHARACTER (RED)';

  @override
  String get jokerWinOne => 'WIN A JOKER';

  @override
  String get jokerLockedSubtitle => 'locked';

  @override
  String get jokerAdUnlockSubtitle => '🎬 ad → joker';

  @override
  String get jokerHintUsedSubtitle => 'used · 🎬';

  @override
  String get jokerRedLockedToast =>
      'No more red jokers for today on this level — earn one via the weekly puzzle\'s global top 10%, or in the shop.';

  @override
  String get tipInputTitle => '⌨️ Tiles or keyboard?';

  @override
  String get tipInputBody =>
      'You can place letters with the shuffled tiles, or with an AZERTY or QWERTY keyboard where the offered letters light up. Pick your mode: you can change it anytime in Settings.';

  @override
  String get nerfRevealWordTitle => '📖 One-word title';

  @override
  String nerfRevealWordBody(int count) {
    return 'This title is a single word: “Reveal a word” will only uncover about a third of its letters ($count here), not the whole word.';
  }

  @override
  String get nerfRevealWordUse => 'USE ANYWAY';

  @override
  String get pitchDifferentColorHint =>
      'Tap a name whose color is different from the joker you selected.';

  @override
  String resultInFilm(String film) {
    return ', in $film';
  }

  @override
  String get resultSeeFilmSheet => 'See the film page';

  @override
  String get resultNextFilm => 'NEXT';

  @override
  String get worldComplete => 'WORLD COMPLETE!';

  @override
  String get worldChooseNext => 'Choose the next world';

  @override
  String worldNumber(int n) {
    return 'WORLD $n';
  }

  @override
  String worldStartHint(int count) {
    return 'Starting hint: the next $count puzzles belong to this category.';
  }

  @override
  String get instructionsTitle => 'HOW TO PLAY';

  @override
  String get instructionsIntro =>
      'Guess the film\'s title from a pitch where the characters are given \"masked\" names. Use the jokers to help you, then rebuild the title letter by letter.';

  @override
  String get instructionsColorsHeader => 'WHAT THE COLORS MEAN';

  @override
  String get instrColorGreen => 'Green';

  @override
  String get instrColorRed => 'Red';

  @override
  String get instrColorBlue => 'Blue';

  @override
  String get instrColorOrange => 'Orange';

  @override
  String get instrColorViolet => 'Purple';

  @override
  String get instructionsLegendGreen =>
      'The real name of the character in this film.';

  @override
  String get instructionsLegendRed =>
      'A character from an OTHER film played by the same actor — a trap.';

  @override
  String get instructionsLegendBlue => 'The name of the real actor.';

  @override
  String get instructionsLegendOrange =>
      'ANOTHER actor who played the same role elsewhere — can\'t be revealed directly, you first need to turn it red with a Red Joker.';

  @override
  String get instructionsLegendViolet =>
      'A family or close relationship with the actor or character.';

  @override
  String get instructionsJokersHeader => 'THE JOKERS';

  @override
  String get instructionsMinorHeader => 'Minor';

  @override
  String get instructionsMajorHeader => 'Major';

  @override
  String get instructionsSpecialHeader => 'Special';

  @override
  String get instrJokerRevealLabel => 'Reveal';

  @override
  String get instrJokerRevealDesc =>
      'Reveals a random letter in the answer grid.';

  @override
  String get instrJokerEliminateLabel => 'Eliminate';

  @override
  String get instrJokerEliminateDesc =>
      'Removes 3 decoy (fake) letters from the letter pool.';

  @override
  String get instrJokerCharacterLabel => 'Character';

  @override
  String get instrJokerCharacterDesc =>
      'Reveals the real character name in place of a hidden name.';

  @override
  String get instrJokerActorLabel => 'Actor';

  @override
  String get instrJokerActorDesc =>
      'Reveals the real actor\'s name in place of a hidden name.';

  @override
  String get instrJokerHintLabel => 'Hint';

  @override
  String get instrJokerHintDesc =>
      'Reveals an extra clue about the film, shown below the pitch.';

  @override
  String get instrJokerRevealWordLabel => 'Reveal a word';

  @override
  String get instrJokerRevealWordDesc =>
      'Reveals a whole word of the answer, at most 40% of the letters to find (otherwise the shortest one). If the title is a single word, it only uncovers about a third of its letters.';

  @override
  String get instrJokerRedLabel => 'Character (red)';

  @override
  String get instrJokerRedDesc =>
      'Turns an orange name red (the Actor/Character jokers then take over normally). Only appears on puzzles with an orange name. Obtained 3 ways: a guaranteed ad (once per level concerned), the weekly puzzle\'s global top 10%, or the shop.';

  @override
  String get instrJokerSkipLabel => 'Skip for good';

  @override
  String get instrJokerSkipDesc =>
      'Solves the current level and reveals its answer. Available in the shop.';

  @override
  String get instructionsTabJokers => 'Jokers';

  @override
  String get instructionsTabModes => 'Game modes';

  @override
  String get instructionsEarnHeader => 'EARNING JOKERS';

  @override
  String get instrEarnAd =>
      '\"Win a joker\": one ad = one random joker, usually a minor one. A joker you already hold 5 or more of comes up half as often.';

  @override
  String get instrEarnLevels =>
      'Main game: a minor joker at level 5 of each world, then a minor and a major one when you finish the world.';

  @override
  String get instrEarnModes =>
      'The Weekly Puzzle (the sooner you solve it, the more you win) and the Daily Challenge (no mistakes, fast time) give jokers too.';

  @override
  String get instrEarnShop => 'The shop sells joker packs.';

  @override
  String get instrEarnEmpty =>
      'A joker at 0 stays on screen, dimmed, until you win another one.';

  @override
  String get instrModeMainTitle => '🎬 Main game';

  @override
  String get instrModeMainDesc =>
      'Find the film from its pitch, where the characters appear as colored names. Rebuild the title from the letters provided. Each world has 10 levels, from Easy to Extreme; you can set a level aside for later.';

  @override
  String get instrModeEnigmeTitle => '🧩 Weekly Puzzle';

  @override
  String get instrModeEnigmeDesc =>
      'One puzzle a week, the same for everyone. The text reveals one letter per hour: guess the subject (film, actor or character) as early as you can, with one free try per day. Jokers are handed out the following week, on your first visit: the sooner you solved it, the more you get, and the global top 10% wins a red joker.';

  @override
  String get instrModeDefiTitle => '🎯 Daily Challenge';

  @override
  String get instrModeDefiDesc =>
      'One theme a day (a \"topic\") with all its answers on screen. For each clue, tap the right answer as fast as you can: each mistake adds 5 seconds. A flawless run and a fast time earn jokers.';

  @override
  String get instrModeMpTitle => '⚔️ Multiplayer';

  @override
  String get instrModeMpDesc =>
      'Face an opponent of your level over 3 rounds: the first to find the answer scores the point. Your Elo rating changes after each match; 5 games a day.';

  @override
  String get instrModePartyTitle => '🎉 Party Mode';

  @override
  String get instrModePartyDesc =>
      'A movie board game for friends and family: everyone on their own phone (join the party with a code), or one phone on the table. 3 rounds and a final, about 25 minutes; a game master checks the answers. Enter it from Party Island, south of the map.';

  @override
  String get streakCalendarTitle => '📅 STREAK CALENDAR';

  @override
  String streakCalendarSubtitle(int streak, int jour, int total) {
    return '$streak day(s) in a row — day $jour of $total';
  }

  @override
  String streakCalendarEventLine(
      String emoji, int day, String label, String date) {
    return '$emoji Day $day — $label ($date): extra bonus!';
  }

  @override
  String get streakLegendMinor => 'Minor bonus — 1 Hint joker';

  @override
  String streakLegendMajor(String days) {
    return 'Major bonus — days $days';
  }

  @override
  String streakLegendCycle(int n) {
    return 'Full cycle — day $n, major bonus ×3';
  }

  @override
  String get streakLegendEvent =>
      'Major film industry event — bonus on top of the day\'s own';

  @override
  String get mpTitle => 'MULTIPLAYER';

  @override
  String get mpAdMatchEarned => '+1 game for today!';

  @override
  String mpHistoryLastMatches(int n) {
    return 'The last $n matches.';
  }

  @override
  String get mpNoMatchYet => 'No match played yet.';

  @override
  String get mpRule1 =>
      'Best of 3 rounds (win at 2 points), 45 to 75 seconds per round depending on the answer\'s length.';

  @override
  String get mpRule2 =>
      'The clue is revealed letter by letter, all letters visible right at 35 seconds.';

  @override
  String get mpRule3 =>
      'Whoever finds the right answer first wins the round. If neither of you finds it in time, you both win the point.';

  @override
  String get mpRule4 =>
      'So a match can end in a tie (2-2 after just 2 rounds).';

  @override
  String get mpRule5 => 'Your Elo rating changes at the end of each match.';

  @override
  String get mpRule6 => '5 games per day, resets at 00:00 GMT.';

  @override
  String get mpYourRank => 'Your rank';

  @override
  String mpTopPercent(String pct) {
    return 'You\'re in the global top $pct%';
  }

  @override
  String get mpChallengePlayer => '⚔️ CHALLENGE A PLAYER';

  @override
  String mpWatchAdForMatch(int watched, int max) {
    return '🎬 Watch an ad for +1 game ($watched/$max)';
  }

  @override
  String get mpComeBackTomorrow => 'Come back tomorrow for more games!';

  @override
  String mpMatchesLeft(int n) {
    return '$n game(s) left today';
  }

  @override
  String get mpQuotaReached => 'Daily quota reached';

  @override
  String get mpHistoryButton => '📜 HISTORY';

  @override
  String get mpWin => 'Win';

  @override
  String get mpLoss => 'Loss';

  @override
  String get mpDraw => 'Tie';

  @override
  String get mpRoundLabel => 'ROUND';

  @override
  String get mpTimeLabel => 'TIME';

  @override
  String get mpYou => 'You';

  @override
  String get mpOpponentFallback => 'Opponent';

  @override
  String mpRoundsWon(int n) {
    return '🏅 $n round(s)';
  }

  @override
  String get mpRoundWon => '🎉 Round won!';

  @override
  String get mpRoundLost => '😔 Your opponent found it first.';

  @override
  String get mpRoundTie => '🤝 Nobody found it — you both win the point.';

  @override
  String get mpMatchWin => '🏆 VICTORY';

  @override
  String get mpMatchLoss => '😔 DEFEAT';

  @override
  String get mpMatchDraw => '🤝 TIE MATCH';

  @override
  String get mpNewTitle => '✨ New title!';

  @override
  String get mpReplay => 'REPLAY';

  @override
  String get mpQuotaReachedFull => 'Daily quota reached — come back tomorrow!';

  @override
  String get shopTitle => 'SHOP';

  @override
  String get shopUnavailable => 'Shop unavailable right now.';

  @override
  String get shopRestore => 'Restore purchases';

  @override
  String get shopRestoreDone =>
      'Check started: if you had bought ad removal, it is back.';

  @override
  String shopCompareAtNote(String price) {
    return 'instead of $price separately';
  }

  @override
  String get shareButton => 'Share';

  @override
  String get shareAskFriend => 'Ask a friend';

  @override
  String get shareInviteFriends => '📣 Invite friends';

  @override
  String shareLevelText(
      int world, int level, String grid, String details, String link) {
    return '🎬 Plot Twist(ed) · World $world-$level\n$grid$details\nCan you beat that? 👉 $link';
  }

  @override
  String shareDefiText(
      String theme, String grid, String time, String penalty, String link) {
    return '🎯 Plot Twist(ed) · Daily Challenge: $theme\n$grid⏱️ $time$penalty\nCan you beat it? 👉 $link';
  }

  @override
  String shareEnigmeText(
      int number, String bar, int day, String time, String link) {
    return '🕵️ Plot Twist(ed) · Puzzle of the Week #$number\n$bar\nSolved on day $day/7 in $time\nYour turn! 👉 $link';
  }

  @override
  String shareEventText(int number, String grid, String details, String link) {
    return '🎃 Plot Twist(ed) · Halloween $number/30\n$grid$details\nYour turn 👉 $link';
  }

  @override
  String get shareNoJoker => 'no jokers 💪';

  @override
  String get shareSkipped => '⏭️ skipped with a joker';

  @override
  String sharePenalty(int seconds) {
    return ' (incl. $seconds s penalty)';
  }

  @override
  String shareDuelWinText(String score, String link) {
    return '⚔️ Won a $score duel on Plot Twist(ed)! Come and face me 👉 $link';
  }

  @override
  String shareDuelLossText(String score, String link) {
    return '⚔️ Lost a $score duel on Plot Twist(ed)… Who\'ll avenge me? 👉 $link';
  }

  @override
  String shareDuelDrawText(String score, String link) {
    return '⚔️ $score draw in a Plot Twist(ed) duel! Your turn 👉 $link';
  }

  @override
  String shareAskFriendText(String pitch, String mask, String link) {
    return '🆘 Help me find this movie!\n\n$pitch\n\n🔤 $mask\n\nCareful, the colored names are booby-trapped 😉 Play Plot Twist(ed) too 👉 $link';
  }

  @override
  String shareAskFriendEnigmeText(
      String category, String text, String mask, String link) {
    return '🆘 Help me solve the Puzzle of the Week!\n\n🧩 $category\n$text\n\n🔤 $mask\n\nPlay Plot Twist(ed) too 👉 $link';
  }

  @override
  String shareInviteText(String link) {
    return 'I\'m playing Plot Twist(ed), the movie quiz where names lie 🎬 One movie pitch, booby-trapped names, a title to find. It\'s free 👉 $link';
  }

  @override
  String get nameInfoGreen => 'Green: the character\'s real name';

  @override
  String get nameInfoRed => 'Red: another role by the same actor (trap)';

  @override
  String get nameInfoBlue => 'Blue: the actor\'s name';

  @override
  String get nameInfoOrange => 'Orange: another actor who played this role';

  @override
  String get nameInfoViolet =>
      'Purple: someone close to the actor or character';

  @override
  String get wheelHomeLabel => 'Daily reel';

  @override
  String get wheelTitle => 'DAILY REEL';

  @override
  String get wheelSubtitle => 'One free spin every day: try your luck!';

  @override
  String get wheelSpin => 'SPIN';

  @override
  String get wheelRespin => 'SPIN AGAIN';

  @override
  String get wheelComeBack => 'Come back tomorrow for a new free spin!';

  @override
  String get wheelYouWin => 'YOU WIN';

  @override
  String get wheelOdds =>
      'Odds: each minor joker 15%, each major 10%, all 3 minors 15%, all 3 majors 10%.';

  @override
  String get homeHalloweenEvent => '🎃 HALLOWEEN EVENT';

  @override
  String get evtTitle => 'HALLOWEEN EVENT';

  @override
  String get evtIntroTitle => 'WHAT IF THE VILLAINS WERE RIGHT?';

  @override
  String get evtIntro =>
      'Why does nobody ever try to understand the villains? For Halloween, they finally tell their side of the story. After all, being bad isn\'t so bad…';

  @override
  String get evtIntro2 =>
      '30 horror and Halloween movies told by their villain: can you find them all?';

  @override
  String get evtRules =>
      '10 pitches open on day one, then 2 more every day. Jokers: Reveal, Eliminate and Reveal a word. A free joker every 5 pitches found.';

  @override
  String get evtUntil => 'Until November 8';

  @override
  String evtProgress(int found, int total) {
    return '$found/$total pitches found';
  }

  @override
  String get evtPlay => 'PLAY';

  @override
  String evtPitchNumber(int n, int total) {
    return 'PITCH $n/$total';
  }

  @override
  String get evtComeBack =>
      'You found every pitch available today! Come back tomorrow for more.';

  @override
  String get evtAllDone => 'Well done, you found all 30 event pitches!';

  @override
  String get evtOver => 'The Halloween event is over. Thanks for playing!';

  @override
  String get evtSkipLast =>
      'This is the only pitch available right now: you can\'t skip it.';

  @override
  String get evtSkinsTitle => 'AVATARS TO WIN';

  @override
  String get evtSkinPumpkin => 'Pumpkin head: find your first pitch';

  @override
  String get evtSkinFire => 'Flaming pumpkin: find all 30 pitches';

  @override
  String get evtWellDone => 'WELL DONE!';

  @override
  String get evtSolvedTitle => 'IT WAS…';

  @override
  String evtRewardJoker(String joker) {
    return '+1 $joker joker';
  }

  @override
  String get evtAvatarUnlocked => 'New avatar unlocked: Pumpkin head!';

  @override
  String get evtFinalReward =>
      'All 30 pitches! Bonus: one of each joker + 1 red joker, and the Flaming pumpkin avatar!';

  @override
  String get evtNext => 'NEXT PITCH';

  @override
  String get evtBackToEvent => 'BACK TO THE EVENT';

  @override
  String get avatarEventLocked => 'Event avatars';

  @override
  String get homeAdventEvent => '🎄 ADVENT CALENDAR';

  @override
  String get advTitle => 'ADVENT CALENDAR';

  @override
  String get advUntil => 'December 1–25 · catch up until January 3';

  @override
  String get advIntroTitle => 'SANTA GOES TO THE MOVIES';

  @override
  String get advIntro =>
      'This year, Santa is the storyteller! Every day in December, he tells you about a Christmas movie his own way: his rounds, his elves, his nice list… Can you pick the right title without falling into the traps?';

  @override
  String get advIntro2 =>
      '24 Christmas movies, plus a bonus door on the 25th: one door to open every day!';

  @override
  String get advRules =>
      'A new door opens every day at midnight: 4 titles, only one is right, the other 3 are traps. Solve it the same day to win a joker. Missed doors can be caught up until January 3, without the joker. Joker: Remove a trap (uses one Reveal joker).';

  @override
  String get advSkinHat => 'Santa hat: solve your first door';

  @override
  String get advSkinFinal => 'Snowy Santa hat: solve all 25 doors';

  @override
  String advProgress(int found, int total) {
    return '$found/$total doors solved';
  }

  @override
  String get advToday => 'TODAY';

  @override
  String advCaseNumber(int day) {
    return 'DOOR $day';
  }

  @override
  String get advCaseBonus => 'BONUS DOOR';

  @override
  String advCaseLocked(int day) {
    return 'Patience! This door opens on December $day.';
  }

  @override
  String advPlayDay(int day) {
    return 'PLAY DOOR $day';
  }

  @override
  String get advSantaSays => '🎅 SANTA SAYS';

  @override
  String get advPickTitle => 'Which movie is it? 3 of the 4 answers are traps!';

  @override
  String get advTrap => 'Trap!';

  @override
  String get advRemoveTrap => 'REMOVE A TRAP';

  @override
  String get advOnTimeHint => 'Solve it today: +1 joker!';

  @override
  String get advLateHint =>
      'Catch-up door: the joker is only given on the day itself.';

  @override
  String get advAvatarUnlocked => 'New avatar unlocked: Santa hat!';

  @override
  String get advFinalReward =>
      'All 25 doors! Jackpot: 5 jokers and the Snowy Santa hat avatar!';

  @override
  String get advComeBack =>
      'You\'re all caught up! The next door opens tomorrow.';

  @override
  String get advAllDone =>
      'Well done, you solved all 25 doors! Merry Christmas!';

  @override
  String get advNotYet => 'The calendar opens on December 1. See you soon!';

  @override
  String get advOver =>
      'The Advent calendar is over. Thanks for playing, and happy new year!';

  @override
  String get advNext => 'NEXT DOOR';

  @override
  String get advBackToCalendar => 'BACK TO THE CALENDAR';

  @override
  String shareAdventText(int day, String grid, String details, String link) {
    return '🎄 Plot Twist(ed) · Advent Calendar, door $day\n$grid$details\nYour turn 👉 $link';
  }

  @override
  String get lbHomeButton => 'Leaderboard';

  @override
  String get lbTitle => 'LEADERBOARD';

  @override
  String get lbSubtitle => 'Players in English, ranked by levels solved';

  @override
  String get lbTop => 'TOP 50';

  @override
  String get lbEmpty => 'Nobody here yet. Be the first!';

  @override
  String get lbLegend =>
      'On the right, progress: 16-3 means 15 worlds done and 3 levels into the next one.';

  @override
  String get lbOffline =>
      'Leaderboard unavailable right now. Check your connection.';

  @override
  String get lbRetry => 'TRY AGAIN';

  @override
  String get lbYourPlace => 'YOUR SPOT';

  @override
  String lbRankOf(int rank, int total) {
    final intl.NumberFormat rankNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String rankString = rankNumberFormat.format(rank);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '#$rankString of $totalString';
  }

  @override
  String get lbYou => 'You';

  @override
  String get lbNotJoined =>
      'You\'re not on the leaderboard: only you can see this spot.';

  @override
  String get lbNoScore => 'Solve your first level to get on the leaderboard.';

  @override
  String get lbWaitingFirstLevel =>
      'You\'ll show up as soon as you solve your first level.';

  @override
  String get lbJoinButton => 'JOIN THE LEADERBOARD';

  @override
  String get lbChangeName => 'Change nickname';

  @override
  String get lbLeave => 'Leave';

  @override
  String get lbJoinTitle => 'JOIN THE LEADERBOARD?';

  @override
  String get lbJoinText =>
      'Your nickname and progress will be visible to all players.\nIt\'s optional, and you can leave whenever you want.';

  @override
  String get lbRenameTitle => 'YOUR NICKNAME';

  @override
  String get lbJoinConfirm => 'JOIN';

  @override
  String get lbSave => 'SAVE';

  @override
  String get lbNotNow => 'Not now';

  @override
  String get lbPseudoEmpty => 'Pick a nickname.';

  @override
  String get lbPseudoRefused =>
      'This nickname isn\'t allowed. Pick another one (no insults, links or phone numbers).';

  @override
  String get lbFailed => 'No connection. Try again in a moment.';

  @override
  String get lbJoined => 'Done: you\'re on the leaderboard!';

  @override
  String get lbLeaveTitle => 'LEAVE THE LEADERBOARD?';

  @override
  String get lbLeaveText =>
      'Your nickname and progress will be erased from the leaderboard. Your game itself won\'t change.';

  @override
  String get lbLeaveConfirm => 'LEAVE';

  @override
  String get lbLeft => 'Done: you\'re no longer on the leaderboard.';

  @override
  String get lbSettingsLeave => 'Leave the leaderboard';

  @override
  String get homeParty => '🎉 PARTY MODE';

  @override
  String get partyTitle => '🎉 PARTY MODE';

  @override
  String get partyIntro =>
      'A movie board game for friends or family: everyone on their own phone, or one phone set between the teams. 3 rounds and a final, about 25 minutes.';

  @override
  String get partyAudience => 'WHO\'S PLAYING?';

  @override
  String get partyModeFamily => '👨‍👩‍👧 Family';

  @override
  String get partyModeFriends => '🍿 Friends';

  @override
  String get partyModeFamilyHelp =>
      'More animated and recent movies. In rounds 1 to 3, the names in the pitches are the real ones: the twist only comes in the final.';

  @override
  String get partyModeFriendsHelp =>
      'The names are twisted from round one, just like in the game. Bonus if you find which movie the red name comes from.';

  @override
  String get partyPlayers => 'PLAYERS';

  @override
  String get partyTeams => 'TEAMS';

  @override
  String get partyTeamDefaultNames =>
      'Red Team|Blue Team|Green Team|Yellow Team';

  @override
  String get partyTeamNameHint => 'Team name';

  @override
  String get partyGm => 'GAME MASTER';

  @override
  String get partyGmOddQuestion =>
      'Odd number of players: does someone want to be the game master? They join no team, read the questions and judge the answers.';

  @override
  String get partyGmDedicated => 'Yes, a game master';

  @override
  String get partyGmRotating => 'No, take turns';

  @override
  String get partyGmRotatingHelp =>
      'The game master role rotates: for each round 2 question, a player from another team reads it aloud.';

  @override
  String partyErrorPlayers(int count) {
    return 'You need at least $count players for this setup.';
  }

  @override
  String get partyErrorTeamName => 'Every team needs a name.';

  @override
  String get partyStart => 'START THE PARTY';

  @override
  String get partyNoAds => '';

  @override
  String partyRoundLabel(int n) {
    return 'ROUND $n';
  }

  @override
  String get partyFinalLabel => 'FINAL';

  @override
  String get partyRound1Name => 'The Pitch';

  @override
  String get partyRound1Rules =>
      'The pitch appears word by word. The first team to buzz answers out loud. 3 points for an early buzz, 2 in the middle, 1 at the end. Wrong answer: that team is locked out and the others can buzz.';

  @override
  String get partyRound1Bonus =>
      'Bonus: +1 if the team also gives the origin of the red name (the movie or, if the name is a movie title, the actor who played the role).';

  @override
  String get partyRound2Name => 'Absurd Choice';

  @override
  String get partyRound2Rules =>
      'Each team gets a question in turn. The reader reads the question and the 4 answers out loud; the team being asked picks A, B, C or D. 2 points per right answer.';

  @override
  String get partyRound3Name => 'Ping-Pong';

  @override
  String get partyRound3Rules =>
      'One theme. On its turn, each team has 10 seconds to name a movie, no repeats. A team that dries up is out of the theme. The point goes to the last team that answered right: 3 points per theme.';

  @override
  String get partyFinalName => 'Double Twist';

  @override
  String get partyFinalRules =>
      'Twisted pitches, and harder ones. Find the title (5 points), then who\'s behind the red name: the actor, or the movie that name comes from (5 points).';

  @override
  String get partyGo => 'LET\'S GO';

  @override
  String partyQuestionOf(int n, int total) {
    return '$n/$total';
  }

  @override
  String partyPointsInPlay(int points) {
    String _temp0 = intl.Intl.pluralLogic(
      points,
      locale: localeName,
      other: '$points pts at stake',
      one: '1 pt at stake',
    );
    return '$_temp0';
  }

  @override
  String get partyJudgeGm => 'The game master judges.';

  @override
  String get partyJudgeOthers => 'The other teams judge.';

  @override
  String get partyBuzz => 'BUZZ!';

  @override
  String partyAnswering(String team) {
    return '🔔 $team, your answer!';
  }

  @override
  String get partyRight => '✓ RIGHT';

  @override
  String get partyWrong => '✗ WRONG';

  @override
  String get partyBonusCheck => '+1: the red name\'s movie too';

  @override
  String get partyHoldToSee => '👁 Press and hold to see the answer';

  @override
  String partyAnswerLabel(String answer) {
    return 'Answer: $answer';
  }

  @override
  String partyAcceptedAlso(String names) {
    return 'Also accepted: $names';
  }

  @override
  String partyRedNameFrom(String name, String film) {
    return '\"$name\" comes from: $film';
  }

  @override
  String partyRedNameActor(String name, String actor) {
    return 'Behind \"$name\": $actor';
  }

  @override
  String get partyNobody => 'Nobody got it.';

  @override
  String partyTeamScored(String team, int points) {
    return '$team: +$points';
  }

  @override
  String get partySkip => 'NOBODY KNOWS';

  @override
  String get partyNext => 'NEXT';

  @override
  String get partyItWas => 'IT WAS…';

  @override
  String get partyReaderGm => 'The game master takes the phone.';

  @override
  String partyReaderTeam(String team) {
    return 'Reader: a player from \"$team\".';
  }

  @override
  String partyQuestionFor(String team) {
    return 'Question for: $team';
  }

  @override
  String partyDontLook(String team) {
    return '$team, don\'t look at the screen!';
  }

  @override
  String get partyIAmReader => 'I\'M THE READER';

  @override
  String get partyReadAloud => 'Read the question and the 4 answers out loud.';

  @override
  String get partyHoldCorrect => '👁 Press and hold to see the right answer';

  @override
  String partyCorrectIs(String letter) {
    return 'Right answer: $letter';
  }

  @override
  String get partyShowKeys => 'DONE: SHOW A B C D';

  @override
  String partyChooseFor(String team) {
    return '$team, your answer?';
  }

  @override
  String get partyTrialQuestion => 'Trial question';

  @override
  String partyChoiceRight(int points) {
    return 'Right answer! +$points';
  }

  @override
  String partyChoiceWrong(String letter) {
    return 'Wrong! The right answer was $letter.';
  }

  @override
  String partyThemeLabel(int n, int total) {
    return 'THEME $n/$total';
  }

  @override
  String partyTurnOf(String team) {
    return '$team, name a movie!';
  }

  @override
  String get partyNoRepeat => 'No repeats!';

  @override
  String partyCited(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count movies named',
      one: '1 movie named',
      zero: 'No movies named yet',
    );
    return '$_temp0';
  }

  @override
  String get partyTimeUp => 'Time\'s up!';

  @override
  String get partyStopTheme => 'END THE THEME';

  @override
  String partyThemeWinner(String team, int points) {
    return 'Point to $team! +$points';
  }

  @override
  String get partyThemeNobody => 'Nobody scores on this theme.';

  @override
  String get partyReferenceList => 'REFERENCE LIST';

  @override
  String get partyReferenceToComplete => 'Reference list still to be written.';

  @override
  String get partyFindTitle => 'Find the title!';

  @override
  String partyTwistQuestion(String name) {
    return 'Who\'s behind \"$name\"? The actor, or the movie that name comes from.';
  }

  @override
  String partyTwistTurn(String team) {
    return '$team: title found! Your shot at the twist.';
  }

  @override
  String get partyHandPasses => 'Over to the other teams!';

  @override
  String get partyEndTitle => 'PARTY\'S OVER';

  @override
  String partyWinner(String team) {
    return '🏆 Winner: $team!';
  }

  @override
  String get partyTie => '🏆 It\'s a tie!';

  @override
  String get partyRematch => 'REMATCH?';

  @override
  String get partyHome => 'HOME';

  @override
  String partyShareText(int count, String ranking, String link) {
    return '🎉 Plot Twist(ed) party night · $count teams\n$ranking\nYour turn 👉 $link';
  }

  @override
  String get partyQuitTitle => 'Leave the party?';

  @override
  String get partyQuitBody => 'The current game will be lost.';

  @override
  String get partyQuitConfirm => 'Leave';

  @override
  String get partyScores => 'SCORES';

  @override
  String get partyHowToPlay => 'HOW DO YOU PLAY?';

  @override
  String get partyLinkConnected => '📱 Everyone on their phone';

  @override
  String get partyLinkSingle => '🎲 One phone';

  @override
  String get partyLinkConnectedHelp =>
      'Each player opens Plot Twist(ed) on their own phone and joins the party with a code. Needs internet (Wi-Fi or mobile data). Dice final!';

  @override
  String get partyLinkSingleHelp =>
      'One phone set between the teams, no internet needed. “Double twist” final.';

  @override
  String get partyJoinOpen => '📲 JOIN A PARTY';

  @override
  String get partyYourName => 'YOUR FIRST NAME';

  @override
  String get partyYourNameHint => 'First name';

  @override
  String get partyConnectedRolesHelp =>
      'At least 3 players, including a game master. Players join with the code and pick a team; the host is the game master by default and can pick someone else in the lobby.';

  @override
  String get partyCreate => 'CREATE THE PARTY';

  @override
  String get partyErrorName => 'Please enter a first name.';

  @override
  String get partyConnecting => 'Connecting…';

  @override
  String get partyErrorUnavailable =>
      'Connected mode isn\'t available on this device. Play on one phone instead.';

  @override
  String get partyErrorNetwork =>
      'Couldn\'t connect. Check your network and try again.';

  @override
  String get partyJoinTitle => 'JOIN A PARTY';

  @override
  String get partyCodeLabel => 'PARTY CODE';

  @override
  String get partyJoinCodeHelp => '4 letters, shown on the host\'s phone.';

  @override
  String get partyJoinGo => 'JOIN';

  @override
  String get partyErrorNotFound => 'No party with this code.';

  @override
  String get partyErrorExpired => 'This party is more than 24 hours old.';

  @override
  String get partyErrorEnded => 'This party is over.';

  @override
  String get partyRoomCodeHelp =>
      'The other players open Plot Twist(ed), tap Party Island on the map, then “Join a party”, and type this code.';

  @override
  String get partyRoomQrHelp =>
      'Or scan this QR code from “Join a party”. Don\'t have the game yet? The phone\'s camera leads to the free download.';

  @override
  String get partyJoinScan => 'SCAN THE QR CODE';

  @override
  String get partyScanTitle => 'SCAN THE QR CODE';

  @override
  String get partyScanHint =>
      'Point the camera at the QR code on the host\'s phone.';

  @override
  String get partyScanDenied => 'No camera access. Go back and type the code.';

  @override
  String get partyScanError => 'Camera unavailable. Go back and type the code.';

  @override
  String partyRoomPlayers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count players',
      one: '1 player',
    );
    return '$_temp0';
  }

  @override
  String get partyRoomTapTeam => 'Tap a team to join it.';

  @override
  String partyRoomYou(String name) {
    return '$name (you)';
  }

  @override
  String get partyRoomGmCard => '🎙 Game master';

  @override
  String get partyRoomGmHelp =>
      'Odd number of players: one player can be the game master. They join no team, read the questions and judge the answers. Otherwise, the role rotates.';

  @override
  String get partyRoomGmFree => 'Free: tap to be the game master';

  @override
  String get partyRoomEmptyTeam => 'Nobody yet';

  @override
  String partyRoomWaitHost(String name) {
    return 'Waiting for $name to start…';
  }

  @override
  String partyRoomProblemTeam(String team) {
    return '“$team” needs at least one player.';
  }

  @override
  String get partyRoomProblemPlayers => 'You need at least 2 players.';

  @override
  String get partyRoomProblemTooMany => '30 players at most.';

  @override
  String get partyRoomProblemNoTeam => 'Every player must pick a team.';

  @override
  String get partyRoomQuitHostBody => 'The party will end for all players.';

  @override
  String get partyRoomQuitGuestBody => 'You can come back with the same code.';

  @override
  String partyMeTeam(String name, String team) {
    return 'You: $name · $team';
  }

  @override
  String partyMeGm(String name) {
    return 'You: $name · game master';
  }

  @override
  String partyWaitPilot(String name) {
    return 'Waiting for $name…';
  }

  @override
  String get partyYourTurnAnswer => 'Your turn! Answer out loud.';

  @override
  String get partyLocked => '✗ LOCKED';

  @override
  String partyListen(String team) {
    return '$team: listen to the question!';
  }

  @override
  String partyChoosing(String team) {
    return '$team: answering…';
  }

  @override
  String partyReadBy(String team, String reader) {
    return 'Question for $team, read by $reader';
  }

  @override
  String get partyTheGm => 'the game master';

  @override
  String get partyCiteFilm => 'Your turn! Name a film!';

  @override
  String get partyDiceName => 'Dice final';

  @override
  String get partyDiceRules =>
      'The game master rolls 2 dice, once for the whole table: the total applies to every team. Each team\'s score times that total already shows it some characters of the pitch. Then one more character appears every second, for everyone. Once the whole pitch is shown, the letters of the title appear one by one, every 3 seconds. The first team to type the right title wins the party, whatever its score! Once per final, each team can hit PAUSE for 10 s: nothing new appears, and the other teams can no longer see the text.';

  @override
  String get partyPauseButton => '⏸ PAUSE 10 S';

  @override
  String get partyPauseUsed => '⏸ Pause used';

  @override
  String partyPauseOther(String team, int seconds) {
    return '⏸ $team: pause! Text hidden for $seconds s';
  }

  @override
  String partyPauseMine(int seconds) {
    return '⏸ Your pause: $seconds s left';
  }

  @override
  String get partyDiceRoll => '🎲 ROLL THE DICE';

  @override
  String partyDiceRolled(String team, int d1, int d2, int total) {
    return '$team: $d1 + $d2 = $total';
  }

  @override
  String get partyDiceWaiting => 'Waiting for the dice roll…';

  @override
  String partyDiceHeadStart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count characters head start',
      one: '1 character head start',
      zero: 'No head start',
    );
    return '$_temp0';
  }

  @override
  String get partyDiceGetReady => 'Ready?';

  @override
  String get partyDiceClue => 'THE RIDDLE';

  @override
  String get partyDiceHint =>
      'One more character every second. Type the title!';

  @override
  String get partyProposalHint => 'The film\'s title';

  @override
  String get partyPropose => 'GUESS';

  @override
  String partyBlocked(int seconds) {
    return 'Wrong! Locked for $seconds s';
  }

  @override
  String partyDiceWinner(String team, String title) {
    return '“$title”! Victory for $team!';
  }

  @override
  String partyDiceNobody(String title) {
    return 'Nobody found it: it was “$title”.';
  }

  @override
  String get partyRematchWait => 'The host can start a rematch.';

  @override
  String get partyEndedHostLeft => 'The host left the party.';

  @override
  String get partyEndedHostGone =>
      'The host isn\'t responding: the party is over.';

  @override
  String get partyHostLate => 'The host isn\'t responding… Waiting.';

  @override
  String get partyRulesJudging =>
      'Answers are judged by the game master: when in doubt, their decision wins.';

  @override
  String get partyJudgeCall => 'When in doubt, the game master decides.';

  @override
  String get partyReferenceIndicative =>
      'Reference list only: the game master (or the other team) has the final say.';

  @override
  String get partyCiteActor => 'Your turn! Name an actor!';

  @override
  String get partySoireeSection => 'THE EVENING';

  @override
  String partySoireeLocked(String when) {
    return 'Available $when';
  }

  @override
  String partyAnswerTimer(int seconds) {
    return '$seconds s to answer';
  }

  @override
  String get partyGmAnswerLabel => 'Answer';

  @override
  String partyReaderWaiting(String team) {
    return '$team: answering… The right answer will show afterwards.';
  }

  @override
  String get partyPingIntroRules =>
      '10 seconds per team to name a movie, no repeats. A team that dries up is out: 3 points to the last team that answered right.';

  @override
  String get partyPingStart => 'START';

  @override
  String partyDiceTotal(int d1, int d2, int total) {
    return 'Dice total: $d1 + $d2 = $total, for every team';
  }

  @override
  String get partyDiceRollOnce => 'One roll for the whole table';

  @override
  String get partyDiceTitleHint =>
      'The whole pitch is shown: one letter of the title every 3 seconds!';

  @override
  String partyDiceChars(int shown, int total) {
    return '$shown / $total characters';
  }

  @override
  String partyReadingTip(String tip) {
    return 'Suggestion: read it $tip';
  }

  @override
  String get partyDidYouKnow => 'Did you know?';

  @override
  String partyRoundEnd(int n) {
    return 'END OF ROUND $n';
  }

  @override
  String get partyRound1Bullets =>
      'The pitch appears word by word.\nBuzz as soon as you know: 3, 2 or 1 point.\nThe game master says Right or Wrong.\nWrong: the pitch stops and the others can buzz.';

  @override
  String get partyRound2Bullets =>
      'One question per team, in turn.\nThe game master reads the question and the 4 answers.\nThe team picks A, B, C or D, then confirms.\n2 points per right answer.';

  @override
  String get partyRound3Bullets =>
      'In turn, each team names a movie from the theme.\n10 seconds per turn.\nNo repeats.\nThe game master decides if an answer is right.\nThe longer you last, the more you score.';

  @override
  String get partyDiceBullets =>
      'The game master rolls the dice, once for everyone.\nThe pitch appears letter by letter.\nGot it? Hit WE GOT IT and answer out loud.\nRight: you win the party!';

  @override
  String get partyRulesButton => 'Rules';

  @override
  String get partyRulesTitle => 'The rules';

  @override
  String get partyHoldPause => 'Pause';

  @override
  String get partyHoldResume => 'Resume';

  @override
  String get partyHeldBanner => '⏸ Game master pause';

  @override
  String get partySkipQuestion => 'Skip';

  @override
  String get partyScoreAdjust => 'Score ±';

  @override
  String get partyScoreFixTitle => 'Fix the scores';

  @override
  String get partyEndRoundNow => 'End round';

  @override
  String get partyClose => 'Close';

  @override
  String partyCorrection(String team, String delta) {
    return 'Game master correction: $team $delta';
  }

  @override
  String get partyResumeButton => 'RESUME';

  @override
  String partyConfirmChoice(String letter) {
    return 'Confirm $letter?';
  }

  @override
  String get partyYes => 'Yes';

  @override
  String get partyChange => 'Change';

  @override
  String get partyFoundIt => 'WE GOT IT!';

  @override
  String partyDiceAnswering(String team) {
    return '$team is answering out loud…';
  }

  @override
  String get partyDiceTurnWait => 'Take turns: another team must try first.';

  @override
  String get partyWinTitle => 'You won!';

  @override
  String get partyLoseTitle => 'So close!';

  @override
  String get partyFinalRanking => 'Final ranking';

  @override
  String get partyRoomWhoGm => 'Who is the game master?';

  @override
  String get partyRoomWhoGmHelp =>
      'The host by default. Tap a player to choose them.';

  @override
  String get partyRoomMakeGm => 'Make game master';

  @override
  String partyRoomProblemNeedMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more players',
      one: '1 more player',
    );
    return '$_temp0';
  }

  @override
  String get partyRoomProblemNoGm => 'Choose the game master';

  @override
  String get partyMin3Rule =>
      'At least 3 players, including a game master: whoever holds the phone reads and judges.';

  @override
  String get partyGmAlways =>
      'The game master is whoever holds the phone: they read the questions and say Right or Wrong.';

  @override
  String get partyBonusCheckActor => '+1: the actor of the red role too';

  @override
  String partyRedNameActorBonus(String name, String actor) {
    return 'Bonus: “$name” is played by $actor';
  }

  @override
  String get partyDicePick => 'Pick the movie';

  @override
  String get partyDicePickHelp =>
      'Only you can see the title. Tap the movie to make them guess.';

  @override
  String get partyDiceWaitPick => 'The game master is picking the movie…';

  @override
  String get partyAdSorry =>
      'An ad break now and then: sorry! They fund the game, and we are just a tiny studio. Thank you ❤️';

  @override
  String get partyJokeAdTitle => 'Commercial break (just for laughs)';

  @override
  String get partyJokeAdBanner => 'JOKE AD';

  @override
  String get partyJokeAdHint => 'Read it out loud, in an 80s commercial voice!';

  @override
  String get partyJokeAdListen => 'Listen to the game master: it is a joke ad!';

  @override
  String get partyJokeAdNote => 'Not a real ad: just a joke from the game.';

  @override
  String get partyJokeAdEnd => 'END OF THE AD BREAK';

  @override
  String partyAdWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ad playing for $count players…',
      one: 'Ad playing for 1 player…',
    );
    return '$_temp0';
  }

  @override
  String get partyAdTestTitle => 'AD (test)';

  @override
  String get partyAdTestBody =>
      'Fake ad to test the flow: AdMob does not exist on the web.';

  @override
  String get partyAdClose => 'Close';
}
