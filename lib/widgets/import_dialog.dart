import 'package:dartchess/dartchess.dart' hide Board, File;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';

typedef Imported = ({bool isFen, String text, int plies});

/// Pops with the validated PGN or FEN.
class ImportDialog extends StatefulWidget {
  const ImportDialog({super.key});
  @override
  State<ImportDialog> createState() => _ImportState();
}

class _ImportState extends State<ImportDialog> {
  final _input = TextEditingController();
  bool _fen = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _load() {
    final text = _input.text.trim();
    var plies = 0;
    try {
      if (_fen) {
        Chess.fromSetup(Setup.parseFen(text));
      } else {
        final game = PgnGame.parsePgn(text);
        var pos = PgnGame.startingPosition(game.headers);
        for (final node in game.moves.mainline()) {
          pos = pos.play(pos.parseSan(node.san)!);
          plies++;
        }
        if (plies == 0) throw const FormatException();
      }
    } catch (_) {
      setState(() => _error = _fen ? 'Invalid FEN' : 'Invalid PGN');
      return;
    }
    Navigator.pop<Imported>(context, (isFen: _fen, text: text, plies: plies));
  }

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: walnut,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: const BorderSide(color: brass, width: 1.5)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(
                  child: Text('Paste PGN or FEN', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: true, label: Text('FEN')),
                ButtonSegment(value: false, label: Text('PGN')),
              ],
              selected: {_fen},
              onSelectionChanged: (s) => setState(() {
                _fen = s.first;
                _error = null;
                _input.clear();
              }),
            ),
            const SizedBox(height: 12),
            // Not maxLines: 1, which would strip the newlines inside a pasted PGN.
            TextField(
              controller: _input,
              minLines: 1,
              maxLines: 4,
              autofocus: true,
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(
                hintText: _fen ? 'FEN' : 'PGN',
                errorText: _error,
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.content_paste),
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (!mounted || data?.text == null) return;
                    setState(() {
                      _input.text = data!.text!;
                      _error = null;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))),
              const SizedBox(width: 12),
              Expanded(
                  child: FilledButton(onPressed: _input.text.trim().isEmpty ? null : _load, child: const Text('Load'))),
            ]),
          ]),
        ),
      );
}
