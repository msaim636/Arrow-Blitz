import 'package:flutter/material.dart';
import 'package:arrowblitz_rapid/arrowblitz_rapid.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final pack = await RapidPack.load();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'RapidBody',
        colorSchemeSeed: const Color(0xff1586ef),
      ),
      home: RapidPreview(pack: pack),
    ),
  );
}

const ink = Color(0xff103c74);
const sky = Color(0xff1187f6);
TextStyle title(double n, [Color c = ink]) =>
    TextStyle(fontFamily: 'RapidTitle', fontSize: n, color: c, height: 1.1);

/// Standalone example only. The production app keeps its own best-score store.
class RapidPreview extends StatefulWidget {
  const RapidPreview({super.key, required this.pack});
  final RapidPack pack;
  @override
  State<RapidPreview> createState() => _RapidPreviewState();
}

class _RapidPreviewState extends State<RapidPreview>
    with WidgetsBindingObserver {
  late RapidRound round;
  late RapidController sample;
  int selected = 1, best = 0;
  @override
  void initState() {
    super.initState();
    sample = RapidController(widget.pack.level(1));
    round = RapidRound(
      widget.pack,
      onFinished: (score) {
        if (score > best) best = score;
      },
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed && round.playing) round.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    sample.dispose();
    round.dispose();
    super.dispose();
  }

  Future<void> choose() async {
    if (round.playing || round.status == RapidStatus.paused) return;
    String query = '';
    final id = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final options = widget.pack.levels
              .where(
                (b) =>
                    query.isEmpty ||
                    b.id.toString() == query ||
                    b.name.toLowerCase().contains(query),
              )
              .toList();
          return AlertDialog(
            title: const Text('Choose a board'),
            content: SizedBox(
              width: 350,
              height: 390,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Number or shape',
                    ),
                    onChanged: (v) =>
                        update(() => query = v.toLowerCase().trim()),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: options.length,
                      itemBuilder: (context, i) {
                        final b = options[i];
                        return ListTile(
                          leading: Text('${b.id}'),
                          title: Text(b.name),
                          onTap: () => Navigator.pop(context, b.id),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
    if (id != null && mounted) reset(id);
  }

  void reset(int id) {
    sample.dispose();
    round.dispose();
    setState(() {
      selected = id;
      sample = RapidController(widget.pack.level(id));
      round = RapidRound(
        widget.pack,
        onFinished: (score) {
          if (score > best) best = score;
        },
      );
    });
  }

  void help() {
    if (round.playing) round.pause();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rapid Fire'),
        content: const Text(
          'Tap an arrow with a clear path from its head to the edge. Look across gaps. Clear all 16 arrows to score a point and start the next board on the same 60-second clock.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Widget pill(IconData icon, String value, Color color) => Expanded(
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.all(7),
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 6),
            Text(value, style: title(23)),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xff9edfff),
        image: DecorationImage(
          image: AssetImage('assets/meadow.png'),
          fit: BoxFit.cover,
        ),
      ),
      child: SafeArea(
        child: ListenableBuilder(
          listenable: round,
          builder: (context, _) {
            final idle = round.status == RapidStatus.ready,
                paused = round.status == RapidStatus.paused,
                done = round.status == RapidStatus.finished;
            final c = idle ? sample : round.puzzle;
            final seconds = round.seconds == 60
                ? '1:00'
                : '0:${round.seconds.toString().padLeft(2, "0")}';
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Browse',
                        onPressed: idle || done ? choose : null,
                        icon: const Icon(Icons.grid_view_rounded),
                      ),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Rapid Fire',
                            style: title(42, Colors.white).copyWith(
                              shadows: const [
                                Shadow(
                                  color: ink,
                                  offset: Offset(0, 3),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Help',
                        onPressed: help,
                        icon: const Icon(Icons.help_outline_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      pill(Icons.check_box_rounded, '${round.score}', sky),
                      pill(
                        Icons.timer_rounded,
                        seconds,
                        round.seconds <= 10 ? Colors.red : sky,
                      ),
                      pill(
                        Icons.emoji_events_rounded,
                        '${round.score > best ? round.score : best}',
                        Colors.amber,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: round.seconds / 60,
                    color: Colors.amberAccent,
                    backgroundColor: sky,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x668ac0dc),
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.level.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: title(23),
                                ),
                              ),
                              Text(
                                'Board ${c.level.id} / 250',
                                style: const TextStyle(color: ink),
                              ),
                            ],
                          ),
                          Expanded(
                            child: paused || done
                                ? Center(
                                    child: FittedBox(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.emoji_events_rounded,
                                            color: Colors.amber,
                                            size: 64,
                                          ),
                                          Text(
                                            paused ? 'Paused' : "Time’s Up!",
                                            style: title(38),
                                          ),
                                          Text(
                                            '${round.score} cleared',
                                            style: title(27, sky),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : RapidBoard(
                                    controller: c,
                                    enabled: round.playing,
                                    onTap: round.tap,
                                  ),
                          ),
                          Text(
                            idle
                                ? '16 arrows per board  •  60 seconds'
                                : paused
                                ? 'Clock paused'
                                : done
                                ? 'Best  •  $best'
                                : '${c.remaining} arrows left',
                            style: const TextStyle(color: ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: sky,
                            minimumSize: const Size(186, 52),
                            side: const BorderSide(
                              color: Colors.white,
                              width: 2,
                            ),
                          ),
                          onPressed: round.playing
                              ? round.pause
                              : paused
                              ? round.resume
                              : () => round.start(firstId: selected),
                          child: Text(
                            round.playing
                                ? 'Pause'
                                : paused
                                ? 'Resume'
                                : done
                                ? 'Retry'
                                : 'Play 60s',
                            style: title(24, Colors.white),
                          ),
                        ),
                      ),
                      if (done || paused)
                        IconButton.filledTonal(
                          onPressed: () => reset(selected),
                          tooltip: 'Home',
                          icon: const Icon(Icons.home_rounded),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}
