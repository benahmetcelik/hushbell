import 'package:flutter/material.dart';

import '../app_state.dart';
import 'moon_sun.dart';
import '../domain/alarm.dart';
import '../domain/next_ring.dart';
import 'editor_screen.dart';

class AlarmsScreen extends StatelessWidget {
  const AlarmsScreen({super.key, required this.state, required this.onSettings});
  final AppState state;
  final VoidCallback onSettings;

  Future<void> _edit(BuildContext context, Alarm a, {bool isNew = false}) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => EditorScreen(state: state, alarm: a, isNew: isNew)));
    if (saved != true || !context.mounted) return;
    final r = nextRing(a, state.wallNow);
    if (r != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.tr('rings_prefix', {'when': state.ringsIn(r)}))));
    }
    if (!state.permAsked) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(state.tr('perm_title')),
          content: Text(state.tr('perm_body')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(state.tr('not_now'))),
            FilledButton(key: const Key('perm_ok'), onPressed: () => Navigator.pop(ctx, true), child: Text(state.tr('continue'))),
          ],
        ),
      );
      if (go == true) await state.askPermissions();
    }
    await state.naturalBreak('after_save');
  }

  String _days(Alarm a) {
    if (!a.repeats) return state.tr('once');
    if (a.days.length == 7) return state.tr('every_day');
    return a.days.map((d) => state.tr('wd_$d')).join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final s = state;
    return AnimatedBuilder(
      animation: s,
      builder: (context, _) {
        final list = [...s.alarms]..sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
        return Scaffold(
          appBar: AppBar(title: Text(s.tr('alarms_title'))),
          floatingActionButton: FloatingActionButton.extended(
            key: const Key('add_alarm'),
            onPressed: s.canAdd ? () => _edit(context, s.newAlarm(), isNew: true) : null,
            icon: const Icon(Icons.add),
            label: Text(s.tr('add_alarm')),
          ),
          body: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(key: const Key('empty_art'), width: 220, height: 120, child: CustomPaint(painter: MoonToSunPainter(Theme.of(context).colorScheme))),
                      const SizedBox(height: 16),
                      Text(s.tr('empty_alarms'), key: const Key('empty_state'), style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      Text(s.tr('empty_hint'), textAlign: TextAlign.center),
                    ]),
                  ),
                )
              : ListView(padding: const EdgeInsets.only(bottom: 96, top: 8), children: [
                  if (s.mayNotRing)
                    Card(
                      color: Theme.of(context).colorScheme.errorContainer,
                      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                      child: ListTile(
                        key: const Key('may_not_ring'),
                        leading: const Icon(Icons.warning_amber_rounded),
                        title: Text(s.tr('may_not_ring')),
                        subtitle: Text(s.tr('reliability_title')),
                        onTap: onSettings,
                      ),
                    ),
                  for (final a in list) _card(context, a),
                ]),
        );
      },
    );
  }

  Widget _card(BuildContext context, Alarm a) {
    final s = state;
    final r = nextRing(a, s.wallNow);
    final t = Theme.of(context).textTheme;
    return Card(
      key: Key('alarm_${a.id}'),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _edit(context, a),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.fmtTime(a.hour, a.minute), style: t.displaySmall?.copyWith(fontWeight: FontWeight.w300)),
                if (a.label.isNotEmpty) Text(a.label, style: t.titleMedium),
                Text(_days(a), style: t.bodyMedium),
                if (r != null && a.enabled) Text(s.tr('rings_prefix', {'when': s.ringsIn(r)}), style: t.bodySmall),
                if (a.skipNext && a.enabled) Text(s.tr('skipping_next'), style: t.bodySmall),
              ]),
            ),
            Switch(key: Key('switch_${a.id}'), value: a.enabled, onChanged: (v) => s.toggle(a, v)),
          ]),
        ),
      ),
    );
  }
}
