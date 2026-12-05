import 'package:flutter/material.dart';

const kThemeSeeds = <Color>[Color(0xFFE8895B), Color(0xFF4A4E9C), Color(0xFF2E7D6B), Color(0xFFC0527A)];
const kThemeIsPro = [false, false, true, true];

ThemeData buildTheme(Brightness b, int themeIndex) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: kThemeSeeds[themeIndex.clamp(0, 3)], brightness: b),
      useMaterial3: true,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );

// Pad identity = colour + shape + position (never colour alone).
const kPadColors = [Color(0xFFE8895B), Color(0xFF4A8FE0), Color(0xFF3FA37A), Color(0xFFB65AC6)];
const kPadIcons = [Icons.circle, Icons.square_rounded, Icons.change_history_rounded, Icons.star_rounded];

String sound(String id) => 'snd_$id';
