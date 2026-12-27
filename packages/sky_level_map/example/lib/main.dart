// This is an isolated visual demo. Do not copy this demo's state into the game.
import 'package:flutter/material.dart';
import 'package:sky_level_map/sky_level_map.dart';

void main() => runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: MapDemo()));

class MapDemo extends StatefulWidget {
  const MapDemo({super.key});
  @override
  State<MapDemo> createState() => _MapDemoState();
}

class _MapDemoState extends State<MapDemo> {
  int _level = 5;
  static const int _total = 100;
  bool _finished = false;

  Future<void> _showExampleRound(int level) async {
    final won = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Level $level'),
        content: const Text('This demo lets you test the map after a win.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Back')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simulate win')),
        ],
      ),
    );
    if (!mounted || won != true) return;
    setState(() {
      if (level == _total) {
        _finished = true;
      } else {
        _level++;
      }
    });
  }

  void _showTab(String name) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$name tapped in the demo.')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SkyLevelMap(
          currentLevel: _level,
          totalLevels: _total,
          isComplete: _finished,
          onPlay: _showExampleRound,
          onMain: () => _showTab('Main'),
          onDaily: () => _showTab('Daily'),
          onMe: () => _showTab('Me'),
        ),
      );
}
