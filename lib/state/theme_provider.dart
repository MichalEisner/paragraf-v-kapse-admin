import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Přepínač Light / Dark / System režimu pro celou aplikaci.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
