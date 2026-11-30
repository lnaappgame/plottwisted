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
}
