import 'dart:async';
import 'package:flutter/material.dart';
import 'level_sounds.dart';
import 'package:arrowblitz_shapes/arrowblitz_shapes.dart';
import 'package:arrowblitz_ui/arrowblitz_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final sounds = LevelSounds();
  final ready = sounds.prepare();
  final pack = await ShapePack.load();
  await ready.timeout(const Duration(seconds: 2), onTimeout: () {});
  runApp(MaterialApp(
    title: 'ArrowBlitz • Levels',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        fontFamily: 'packages/arrowblitz_ui/SkyBody',
        colorSchemeSeed: const Color(0xff0b73ea),
        useMaterial3: true),
    home: Playground(pack: pack, sounds: sounds),
  ));
}

/// Preview host. Inside the full game, keep its real route, saves and counters.
class Playground extends StatefulWidget {
  const Playground({super.key, required this.pack, this.start = 1, this.sounds});
  final ShapePack pack;
  final LevelSounds? sounds;
  final int start;
  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<Playground> {
  late ShapeController board;
  int lives = 3, hints = 3;
  bool night = false;
  @override
  void initState() {
    super.initState();
    board = ShapeController(widget.pack.level(widget.start));
  }

  @override
  void dispose() {
    final sounds = widget.sounds;
    if (sounds != null) unawaited(sounds.dispose());
    board.dispose();
    super.dispose();
  }

  void open(int id) {
    if (!mounted) return;
    final previous = board;
    setState(() {
      board = ShapeController(widget.pack.level(id));
      lives = hints = 3;
    });
    previous.dispose();
  }

  Future<void> choose() async {
    final id = await showDialog<int>(
        context: context,
        builder: (context) {
          String query = '';
          return StatefulBuilder(builder: (context, update) {
            final levels = widget.pack.levels
                .where((b) =>
                    query.isEmpty ||
                    b.id.toString().startsWith(query) ||
                    b.name.toLowerCase().contains(query) ||
                    b.kind.toLowerCase().startsWith(query) ||
                    b.difficulty.toLowerCase().startsWith(query))
                .toList();
            return AlertDialog(
                title: const Text('Choose a level'),
                content: SizedBox(
                    width: 380,
                    height: 450,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextField(
                          decoration: const InputDecoration(
                              hintText: 'Level number or shape',
                              prefixIcon: Icon(Icons.search)),
                          onChanged: (s) =>
                              update(() => query = s.toLowerCase().trim())),
                      Expanded(
                          child: levels.isEmpty
                              ? const Center(child: Text('No matching levels'))
                              : ListView.builder(
                                  itemCount: levels.length,
                                  itemBuilder: (context, k) {
                                    final b = levels[k];
                                    return ListTile(
                                      leading: Text('${b.id}'),
                                      title: Text(b.name),
                                      subtitle: Text(
                                          '${b.difficulty} • ${b.paths.length} arrows'),
                                      selected: b.id == board.level.id,
                                      onTap: () => Navigator.pop(context, b.id),
                                    );
                                  }))
                    ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'))
                ]);
          });
        });
    if (id != null) open(id);
  }

  Future<void> help() async {
    await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(board.level.name),
              content: const Text(
                  'Tap any part of an arrow. Its head needs a clear line to the edge, even across a gap. A blocked arrow bumps, returns red and costs one heart. Clear its path and tap it again. Pinch to zoom and drag to pan. Tap Back to choose any of the 300 levels.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Got it'))
              ],
            ));
  }

  Future<void> settings() async {
    final result = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
              title: const Text('Board options'),
              children: [
                for (final pair in [
                  ('pick', 'Choose a level'),
                  ('retry', 'Restart level'),
                  ('night', night ? 'Light mode' : 'Dark mode'),
                  if (widget.sounds != null)
                    ('sound', widget.sounds!.enabled ? 'Mute sound' : 'Enable sound'),
                  ('help', 'How to play')
                ])
                  SimpleDialogOption(
                      onPressed: () => Navigator.pop(context, pair.$1),
                      child: Text(pair.$2)),
              ],
            ));
    if (!mounted) return;
    switch (result) {
      case 'pick':
        await choose();
      case 'retry':
        open(board.level.id);
      case 'night':
        setState(() => night = !night);
      case 'sound':
        final sounds = widget.sounds!;
        setState(() => sounds.enabled = !sounds.enabled);
      case 'help':
        await help();
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = board.level.id;
    final isLast = id == widget.pack.levels.length;
    return Scaffold(
        body: ListenableBuilder(
            listenable: board,
            builder: (context, _) {
              if (lives <= 0)
                return ArrowBlitzOutOfLives(
                    level: id,
                    onRetry: () => open(id),
                    onHome: () => open(1),
                    night: night);
              final game = ArrowBlitzGame(
                level: id,
                arrows: board.remaining,
                lives: lives,
                difficulty: board.level.difficulty,
                hints: hints,
                onBack: choose,
                onSettings: settings,
                onDifficulty: help,
                night: night,
                boardColor: night ? const Color(0xff0b2042) : Colors.white,
                onHint: hints > 0 && board.hint == null && !board.cleared
                    ? () {
                        if (board.requestHint()) setState(() => hints--);
                      }
                    : null,
                grid: ShapeBoard(
                  key: ObjectKey(board),
                  controller: board,
                  night: night,
                  onCue: widget.sounds?.play,
                  onBlocked: (_) => setState(() => lives--),
                ),
              );
              if (!board.cleared) return game;
              return Stack(children: [
                game,
                const ModalBarrier(
                    color: Color(0x77052756), dismissible: false),
                Center(
                    child: Card(
                        child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.emoji_events_rounded,
                                      color: Color(0xffffb516), size: 52),
                                  Text('Level $id cleared!',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall),
                                  const SizedBox(height: 14),
                                  FilledButton(
                                      onPressed: () =>
                                          open(isLast ? 1 : id + 1),
                                      child: Text(isLast
                                          ? 'Back to Level 1'
                                          : 'Next level')),
                                  TextButton(
                                      onPressed: choose,
                                      child: const Text('Choose level')),
                                ])))),
              ]);
            }));
  }
}
