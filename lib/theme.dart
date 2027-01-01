import 'package:flutter/material.dart';

const cream = Color(0xFFF4E5CB);
const walnut = Color(0xFF2B180C);
const brass = Color(0xFFE8B563);

/// Black at 65% opacity, behind the bars around the board.
const veil = Color(0xA6000000);

final appTheme = ThemeData(
  brightness: Brightness.dark,
  colorScheme: ColorScheme.fromSeed(seedColor: brass, brightness: Brightness.dark)
      .copyWith(primary: brass, onPrimary: walnut, surface: walnut, onSurface: cream),
  scaffoldBackgroundColor: Colors.transparent,
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.transparent,
    scrolledUnderElevation: 0,
    foregroundColor: cream,
    centerTitle: true,
    titleTextStyle: TextStyle(fontFamily: 'serif', fontSize: 24, fontWeight: FontWeight.bold, color: cream),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(foregroundColor: cream, backgroundColor: const Color(0xCC2B180C), minimumSize: const Size(0, 48))),
  filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(0, 48))),
);

/// Every page paints its own wood, so page transitions never overlap.
class WoodScaffold extends StatelessWidget {
  const WoodScaffold({super.key, this.title, this.actions, this.veiled = false, required this.body});
  final bool veiled;
  final List<Widget>? actions;
  final String? title;
  final Widget body;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            image: DecorationImage(image: AssetImage('assets/wood.jpg'), fit: BoxFit.cover)),
        child: Scaffold(
          appBar: title == null ? null : AppBar(backgroundColor: veiled ? veil : null, title: FittedBox(fit: BoxFit.scaleDown, child: Text(title!)), actions: actions),
          body: SafeArea(child: body),
        ),
      );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = 14});
  final Widget child;
  final double padding;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: const Color(0xDD2B180C),
          borderRadius: BorderRadius.circular(14),
          child: Padding(padding: EdgeInsets.all(padding), child: child),
        ),
      );
}
