import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../services/daily_riddle_state.dart';
import '../../services/game_state.dart';
import '../../services/notification_service.dart';
import 'daily_screen.dart';

/// Toucher un rappel de l'énigme du jour ouvre l'énigme du jour, appli fermée (lancement à froid) comme déjà ouverte,
/// avec la mesure `reminder_open`. Seul un rappel touché déplace le joueur : un simple retour au premier plan ne le
/// sort jamais d'une énigme en cours. Tant que [ready] est faux (intro, tutoriel), la demande attend.
class DailyReminderLink extends StatefulWidget {
  final Widget child;
  final bool ready;
  const DailyReminderLink({super.key, required this.child, required this.ready});

  @override
  State<DailyReminderLink> createState() => _DailyReminderLinkState();
}

class _DailyReminderLinkState extends State<DailyReminderLink> {
  NotificationService? _service;
  bool? _pendingCold;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _service = context.read<NotificationService?>();
    _service?.onOpenDaily = _onRequest;
  }

  @override
  void dispose() {
    if (_service?.onOpenDaily == _onRequest) _service?.onOpenDaily = null;
    super.dispose();
  }

  @override
  void didUpdateWidget(DailyReminderLink old) {
    super.didUpdateWidget(old);
    if (widget.ready && !old.ready) _flush();
  }

  void _onRequest({required bool cold}) {
    _pendingCold = cold;
    if (widget.ready) _flush();
  }

  void _flush() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cold = _pendingCold;
      if (!mounted || cold == null || !widget.ready) return;
      _pendingCold = null;
      _show(cold);
    });
  }

  Future<void> _show(bool cold) async {
    // Déjà à l'écran (la même demande par deux chemins) : on n'empile pas une 2e fois.
    if (_open || context.read<DailyRiddleState?>() == null) return;
    _open = true;
    try {
      context.read<GameState>().analytics.logReminderOpen(cold: cold);
      await DailyScreen.open(context);
    } finally {
      _open = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
