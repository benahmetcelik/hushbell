import 'package:flutter/material.dart';

import '../app_state.dart';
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
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          floatingActionButton: list.isEmpty
              ? null
              : FloatingActionButton.extended(
                  key: const Key('add_alarm'),
                  onPressed: s.canAdd ? () => _edit(context, s.newAlarm(), isNew: true) : null,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(s.tr('add_alarm')),
                ),
          body: CustomScrollView(slivers: [
            SliverAppBar.large(title: Text(s.tr('alarms_title'))),
            if (s.mayNotRing)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Card.filled(
                    margin: EdgeInsets.zero,
                    color: cs.errorContainer,
                    child: ListTile(
                      key: const Key('may_not_ring'),
                      leading: Icon(Icons.warning_rounded, color: cs.onErrorContainer),
                      title: Text(s.tr('may_not_ring'), style: TextStyle(color: cs.onErrorContainer)),
                      subtitle: Text(s.tr('reliability_title'), style: TextStyle(color: cs.onErrorContainer)),
                      trailing: Icon(Icons.chevron_right_rounded, color: cs.onErrorContainer),
                      onTap: onSettings,
                    ),
                  ),
                ),
              ),
            if (list.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _empty(context))
            else
              SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (context, i) => _row(context, list[i]),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ]),
        );
      },
    );
  }

  Widget _empty(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(children: [
        const Spacer(),
        Image.asset(
          dark ? 'assets/illustrations/empty_alarms_dark.png' : 'assets/illustrations/empty_alarms_light.png',
          key: const Key('empty_art'),
          height: 180,
          excludeFromSemantics: true,
        ),
        const SizedBox(height: 24),
        Text(state.tr('empty_alarms'), key: const Key('empty_state'), style: t.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(state.tr('empty_hint'), style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant), textAlign: TextAlign.center),
        const Spacer(flex: 2),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton.icon(
            key: const Key('add_alarm'),
            onPressed: () => _edit(context, state.newAlarm(), isNew: true),
            icon: const Icon(Icons.add_rounded),
            label: Text(state.tr('add_alarm')),
          ),
        ),
      ]),
    );
  }

  Widget _row(BuildContext context, Alarm a) {
    final s = state;
    final r = nextRing(a, s.wallNow);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurfaceVariant;
    final on = a.enabled;
    final info = [if (a.label.isNotEmpty) a.label, _days(a)].join(' · ');
    String? when;
    if (on && a.skipNext) {
      when = s.tr('skipping_next');
    } else if (on && r != null) {
      when = s.tr('rings_prefix', {'when': s.ringsIn(r)});
    }
    return InkWell(
      key: Key('alarm_${a.id}'),
      onTap: () => _edit(context, a),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.fmtTime(a.hour, a.minute),
                  style: t.displaySmall?.copyWith(fontWeight: FontWeight.w600, color: on ? cs.onSurface : muted)),
              const SizedBox(height: 4),
              Text(info, style: t.bodyLarge?.copyWith(color: on ? cs.onSurface : muted), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (when != null) Text(when, style: t.bodyMedium?.copyWith(color: muted)),
            ]),
          ),
          Switch(key: Key('switch_${a.id}'), value: a.enabled, onChanged: (v) => s.toggle(a, v)),
        ]),
      ),
    );
  }
}
