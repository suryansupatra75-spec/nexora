import 'package:flutter/material.dart';

class Appearance extends InheritedWidget {
  const Appearance({
    super.key,
    required this.mode,
    required this.select,
    required super.child,
  });
  final ThemeMode mode;
  final ValueChanged<ThemeMode> select;

  static Appearance? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Appearance>();

  @override
  bool updateShouldNotify(Appearance oldWidget) => mode != oldWidget.mode;
}

class AppearancePicker extends StatelessWidget {
  const AppearancePicker({super.key});
  @override
  Widget build(BuildContext context) {
    final appearance = Appearance.of(context);
    if (appearance == null) return const SizedBox.shrink();
    final brightness = MediaQuery.platformBrightnessOf(context);
    return Card(
      child: Column(
        children: [
          for (final mode in ThemeMode.values)
            RadioListTile<ThemeMode>(
              key: ValueKey(mode),
              value: mode,
              groupValue: appearance.mode,
              onChanged: (value) {
                if (value != null) appearance.select(value);
              },
              title: Text(
                switch (mode) {
                  ThemeMode.system => 'Follow system',
                  ThemeMode.light => 'Light',
                  ThemeMode.dark => 'Dark',
                },
              ),
              subtitle: mode == ThemeMode.system
                  ? Text(
                      brightness == Brightness.dark
                          ? 'Phone is using dark mode'
                          : 'Phone is using light mode',
                    )
                  : null,
              secondary: Icon(
                switch (mode) {
                  ThemeMode.system => Icons.brightness_auto_outlined,
                  ThemeMode.light => Icons.light_mode_outlined,
                  ThemeMode.dark => Icons.dark_mode_outlined,
                },
              ),
            ),
        ],
      ),
    );
  }
}
