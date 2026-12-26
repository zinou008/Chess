import 'package:flutter/material.dart';
import '../app_config.dart';
import '../config.dart';
import '../credits.dart';
import '../theme.dart';
import 'analyze.dart';
import 'editor.dart';
import 'game.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Widget _plaque(BuildContext context, String text, String piece, Widget page) => Transform.rotate(
        angle: .45,
        child: SizedBox(
          width: 290,
          height: 78,
          child: Material(
            color: cream,
            elevation: 10,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22), side: const BorderSide(color: walnut, width: 4)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
              child: Row(children: [
                const SizedBox(width: 14),
                Image.asset('assets/pieces/$piece.png', width: 46),
                Expanded(
                  child: Text(text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontFamily: 'serif', fontSize: 21, fontWeight: FontWeight.bold, color: walnut)),
                ),
                const SizedBox(width: 14),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => WoodScaffold(
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              IconButton(
                tooltip: 'Sign out',
                icon: const Icon(Icons.logout, color: cream),
                style: IconButton.styleFrom(backgroundColor: const Color(0xDD2B180C)),
                onPressed: () => supabase.auth.signOut().catchError((_) {}),
              ),
              const CreditsChip(),
            ]),
          ),
          if (AppConfig.announcement.isNotEmpty) Panel(child: Text(AppConfig.announcement)),
          Expanded(child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 360,
              height: 560,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                _plaque(context, 'Review Game', 'bn', const AnalyzeScreen()),
                const SizedBox(height: 90),
                _plaque(context, 'Play with Friend', 'bk', const GameScreen()),
                const SizedBox(height: 90),
                _plaque(context, 'Custom Game', 'bq', const EditorScreen()),
              ]),
            ),
          ),
        ))]),
      );
}
