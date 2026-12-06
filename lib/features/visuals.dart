import 'package:flutter/material.dart';

// Tap pads are told apart by shape + position (Material Symbols Rounded), never by colour.
// Index 2 is the filled play triangle turned to point up (padTurns), so all four shapes are filled glyphs.
const kPadIcons = [Icons.circle, Icons.square_rounded, Icons.play_arrow_rounded, Icons.star_rounded];
const kPadTurns = [0, 0, 3, 0];

String sound(String id) => 'snd_$id';

/// Section header in the primary colour (Material 3 settings pattern, same as app-core's SettingsHeader).
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 24, 16, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}
