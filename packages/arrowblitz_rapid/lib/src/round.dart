part of '../arrowblitz_rapid.dart';

/// A deck visits every ID once and avoids repeats across cycle boundaries.
class RapidDeck {
  RapidDeck(this.pack, {math.Random? random}) : _rng = random ?? math.Random();
  final RapidPack pack;
  final math.Random _rng;
  final List<int> _ids = [];
  int? _last;
  void reset({int? firstId}) {
    if (firstId != null) pack.level(firstId);
    _ids.clear();
    _ids.addAll(pack.levels.map((b) => b.id).where((n) => n != firstId));
    _ids.shuffle(_rng);
    if (firstId != null) {
      _ids.add(firstId);
    } else if (_ids.last == _last) {
      final other = _ids.first;
      _ids[0] = _ids.last;
      _ids[_ids.length - 1] = other;
    }
  }

  RapidLevel next() {
    if (_ids.isEmpty) reset();
    final id = _ids.removeLast();
    _last = id;
    return pack.level(id);
  }
}

enum RapidStatus { ready, playing, paused, finished }

/// Use this helper when the host has no round controller. With an existing
/// clock, use RapidDeck + RapidController directly and keep a single timer.
class RapidRound extends ChangeNotifier {
  RapidRound(
    RapidPack pack, {
    this.onFinished,
    math.Random? random,
    Duration Function()? monotonicNow,
  }) : deck = RapidDeck(pack, random: random) {
    final watch = Stopwatch()..start();
    _now = monotonicNow ?? (() => watch.elapsed);
  }
  static const limit = Duration(seconds: 60);
  final RapidDeck deck;
  final ValueChanged<int>? onFinished;
  late final Duration Function() _now;
  Timer? _pulse;
  Duration _start = Duration.zero, _bank = Duration.zero;
  RapidController? _puzzle;
  int _score = 0, _seconds = 60;
  RapidStatus _status = RapidStatus.ready;
  RapidStatus get status => _status;
  int get score => _score;
  int get seconds => _seconds;
  RapidController get puzzle => _puzzle!;
  bool get playing => _status == RapidStatus.playing;
  Duration get _elapsed => _bank + (playing ? _now() - _start : Duration.zero);

  void _deal() {
    final old = _puzzle;
    _puzzle = RapidController(deck.next());
    old?.dispose();
  }

  void start({int? firstId}) {
    deck.reset(firstId: firstId);
    _pulse?.cancel();
    _bank = Duration.zero;
    _seconds = 60;
    _score = 0;
    _deal();
    _begin();
  }

  void _begin() {
    _start = _now();
    _status = RapidStatus.playing;
    _pulse = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    notifyListeners();
  }

  bool _tick() {
    if (!playing) return false;
    final spent = _elapsed;
    if (spent >= limit) {
      _pulse?.cancel();
      _seconds = 0;
      _status = RapidStatus.finished;
      _bank = limit;
      final result = _score;
      notifyListeners();
      onFinished?.call(result);
      return false;
    }
    final left = limit.inSeconds - spent.inSeconds;
    if (left != _seconds) {
      _seconds = left;
      notifyListeners();
    }
    return playing;
  }

  void pause() {
    if (!_tick()) return;
    _bank = _elapsed;
    _status = RapidStatus.paused;
    _pulse?.cancel();
    notifyListeners();
  }

  void resume() {
    if (_status == RapidStatus.paused) _begin();
  }

  /// The tap time is decisive. Scoring never waits for the exit animation.
  RapidMove tap(int k) {
    if (!_tick()) return RapidMove.ignored;
    final result = puzzle.tryArrow(k);
    if (result == RapidMove.cleared) {
      _score++;
      _deal();
    }
    if (result == RapidMove.cleared || result == RapidMove.removed) {
      notifyListeners();
    }
    return result;
  }

  @override
  void dispose() {
    _pulse?.cancel();
    _puzzle?.dispose();
    super.dispose();
  }
}
