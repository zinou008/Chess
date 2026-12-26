import 'package:dartchess/dartchess.dart' hide Board, File;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../analysis.dart';
import '../app_config.dart';
import '../credits.dart';
import '../engine.dart';
import '../theme.dart';
import '../widgets/board.dart';
import '../widgets/import_dialog.dart';
import 'self_analyse.dart';
import 'summary.dart';

class AnalyzeScreen extends StatelessWidget {
  const AnalyzeScreen({super.key});

  Widget _option(BuildContext context, IconData icon, String title, String sub, Widget page) => Panel(
        padding: 8,
        child: ListTile(
          leading: Icon(icon, size: 36, color: brass),
          title: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          subtitle: Text(sub),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
        ),
      );

  @override
  Widget build(BuildContext context) => WoodScaffold(
        title: 'Review Game',
        actions: const [Padding(padding: EdgeInsets.only(right: 8), child: CreditsChip())],
        body: ListView(padding: const EdgeInsets.all(16), children: [
          _option(context, Icons.search, 'Self Analyse', 'Move the pieces with live engine help', const SelfAnalyseScreen()),
          _option(context, Icons.star, 'Review Game', 'Full engine review of a PGN or FEN', const ReviewImportScreen()),
        ]),
      );
}

class ReviewImportScreen extends StatefulWidget {
  const ReviewImportScreen({super.key});
  @override
  State<ReviewImportScreen> createState() => _AnalyzeState();
}

class _AnalyzeState extends State<ReviewImportScreen> {
  @override
  void dispose() {
    if (_progress != null) Engine.instance.cancel();
    super.dispose();
  }

  Imported? _game;
  String? _result;
  List<String> _best = [];
  double? _progress;
  bool _checking = false;

  static const _noCredits = 'Not enough credits today. They reset tomorrow.';

  String _reason(Object e) {
    if (e is PostgrestException) {
      return e.message.contains('insufficient credits') ? _noCredits : 'Server error: ${e.message}';
    }
    final text = '$e';
    if (text.contains('SocketException') || text.contains('ClientException')) return 'No internet connection.';
    return text.replaceFirst('Exception: ', '');
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _import() async {
    final game = await showDialog<Imported>(context: context, builder: (_) => const ImportDialog());
    if (game == null || !mounted) return;
    setState(() {
      _game = game;
      _result = null;
      _best = [];
    });
    await _run();
  }

  /// A FEN has no moves to classify, so show the engine's best move instead.
  Future<void> _position(String fen, int depth) async {
    final pos = Chess.fromSetup(Setup.parseFen(fen));
    if (pos.isGameOver) throw Exception('The game is already over in this position');
    await Engine.instance.init();
    final eval = await Engine.instance.evaluate(pos.fen, depth, multiPv: 3);
    final sign = pos.turn == Side.white ? 1 : -1;
    final String score;
    if (eval.mate != null) {
      final m = eval.mate! * sign;
      score = 'Mate in ${m.abs()} for ${m > 0 ? 'White' : 'Black'}';
    } else {
      final v = (eval.cp ?? 0) * sign / 100;
      score = 'Eval ${v > 0 ? '+' : ''}${v.toStringAsFixed(2)}';
    }
    final san = pos.makeSan(pos.normalizeMove(NormalMove.fromUci(eval.best))).$2;
    if (!mounted) return;
    // Charge before showing the answer, so a refused charge shows nothing.
    await spendCredits('pro');
    if (!mounted) return;
    setState(() {
      _result = 'Best move: $san  •  $score\n\n${[for (final l in eval.lines) '${scoreText(l, pos.turn)}   ${pvText(pos, l.pv, 5)}'].join('\n')}';
      _best = [eval.best.substring(0, 2), eval.best.substring(2, 4)];
    });
  }

  Future<void> _run() async {
    final game = _game!;
    final cost = AppConfig.reviewCost;
    final depth = AppConfig.reviewDepth;
    setState(() => _checking = true);
    try {
      final balance = await loadCredits();
      if (!mounted) return;
      if (balance < cost) throw Exception(_noCredits);
      setState(() {
        _checking = false;
        _progress = 0;
      });
      if (game.isFen) {
        await _position(game.text, depth);
      } else {
        final report = await analyze(game.text, depth, (v) {
          if (mounted) setState(() => _progress = v);
        });
        if (!mounted) return;
        await spendCredits('pro');
        if (mounted) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => SummaryScreen(report)));
        }
      }
    } catch (e) {
      if (mounted) _toast(_reason(e));
    }
    if (mounted) {
      setState(() {
        _checking = false;
        _progress = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _checking || _progress != null;
    final game = _game;
    return WoodScaffold(
      title: 'Review Game',
      actions: const [Padding(padding: EdgeInsets.only(right: 8), child: CreditsChip())],
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Panel(
          padding: 4,
          child: ListTile(
            enabled: !busy,
            onTap: _import,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            leading: const Icon(Icons.content_paste, size: 36, color: brass),
            title: const Text('Paste PGN or FEN', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            subtitle: Text(game == null
                ? 'Import any game or position'
                : game.isFen
                    ? 'Position loaded. Tap to change'
                    : 'Game loaded: ${(game.plies + 1) ~/ 2} moves. Tap to change'),
          ),
        ),
        if (game != null && game.isFen)
          Panel(
            padding: 6,
            child: Column(children: [
              Board(fen: game.text, marks: _best),
              if (_result != null) Padding(padding: const EdgeInsets.all(8), child: Text(_result!)),
            ]),
          ),
        if (game != null)
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                    'Stockfish 18 Lite, depth ${AppConfig.reviewDepth}, ${AppConfig.reviewCost} credits. Keep this page open.'),
              ),
              FilledButton(
                onPressed: _checking ? null : _progress != null ? Engine.instance.cancel : _run,
                child: Text(_checking
                    ? 'Checking balance…'
                    : _progress != null
                        ? 'Cancel (${(_progress! * 100).round()}%)'
                        : game.isFen
                            ? 'Analyze position'
                            : 'Analyze game'),
              ),
              if (_progress != null) LinearProgressIndicator(value: game.isFen ? null : _progress),
            ]),
          ),
      ]),
    );
  }
}
