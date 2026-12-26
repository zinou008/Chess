import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

class Line {
  Line(this.cp, this.mate, this.pv);
  final int? cp, mate;
  final List<String> pv;
}

class Eval {
  Eval(this.lines, this.best);
  final List<Line> lines;
  final String best;
  int? get cp => lines.isEmpty ? null : lines.first.cp;
  int? get mate => lines.isEmpty ? null : lines.first.mate;
}

/// Stockfish 18 Lite (WebAssembly) running in a hidden WebView.
class Engine {
  Engine._();
  static final instance = Engine._();
  final _out = StreamController<String>.broadcast();
  final _web = WebViewController();
  Future<void>? _ready;
  bool _up = false;
  bool cancelled = false;
  Future<void> _queue = Future.value();

  Future<void> init() {
    cancelled = false;
    return _ready ??= _start().catchError((Object e) {
      _ready = null;
      throw e;
    });
  }

  Future<void> _start() async {
    // A worker cannot load WebAssembly from app assets, so serve them locally.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final name = request.uri.pathSegments.last;
      try {
        final data = await rootBundle.load('assets/engine/$name');
        request.response.headers.contentType = name.endsWith('.wasm')
            ? ContentType('application', 'wasm')
            : name.endsWith('.js')
                ? ContentType('text', 'javascript')
                : ContentType.html;
        request.response.add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      } catch (_) {
        request.response.statusCode = HttpStatus.notFound;
      }
      await request.response.close();
    });
    await _web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _web.addJavaScriptChannel('Out', onMessageReceived: (m) => m.message.split('\n').forEach(_out.add));
    final ok = _out.stream.firstWhere((l) => l == 'uciok').timeout(const Duration(seconds: 30));
    await _web.loadRequest(Uri.parse('http://127.0.0.1:${server.port}/index.html'));
    await ok;
    _up = true;
  }

  void _say(String command) => _web.runJavaScript('engine.postMessage(${jsonEncode(command)})');

  /// Scores are from the side to move. Searches run one at a time.
  Future<Eval> evaluate(String fen, int depth,
      {int multiPv = 1, bool Function()? stale, void Function(List<Line>, int)? onUpdate}) {
    final result = _queue.then((_) async {
      if (cancelled) throw Exception('Analysis cancelled');
      if (stale?.call() ?? false) return Eval([], '');
      final found = <int, Line>{};
      List<Line> sorted() => [for (final k in found.keys.toList()..sort()) found[k]!];
      var best = '';
      final done = Completer<void>();
      final sub = _out.stream.listen((l) {
        if (l.startsWith('bestmove')) {
          best = l.split(' ')[1];
          if (!done.isCompleted) done.complete();
        }
        final m = RegExp(r' depth (\d+) .*?multipv (\d+) .*?score (cp|mate) (-?\d+).*? pv (.+)').firstMatch(l);
        if (m == null || l.contains('bound')) return;
        final v = int.parse(m[4]!);
        found[int.parse(m[2]!)] = Line(m[3] == 'cp' ? v : null, m[3] == 'mate' ? v : null, m[5]!.split(' '));
        onUpdate?.call(sorted(), int.parse(m[1]!));
      });
      _say('setoption name MultiPV value $multiPv');
      _say('position fen $fen');
      _say('go depth $depth');
      try {
        await done.future;
      } finally {
        await sub.cancel();
      }
      if (cancelled) throw Exception('Analysis cancelled');
      return Eval(sorted(), best);
    });
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  void cancel() {
    cancelled = true;
    stop();
  }

  void stop() {
    if (_up) _say('stop');
  }
}
