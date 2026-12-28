/// Precomputed boards for Levels mode. Host owns lives, hints and progress.
library arrowblitz_shapes;

import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
part 'src/engine.dart';
part 'src/board.dart';
part 'src/progress.dart';
