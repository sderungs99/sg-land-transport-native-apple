// Converts the Flutter app's city.flr into the JSON that CityHeader draws. See README.md.
//
// Static shapes collapse into one layer per run in drawing order. Each part that moves becomes a layer with its
// keyframes. Flare plays the animation, so every number here is what Flutter would draw at time 0.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flare_flutter/base/actor_color.dart';
import 'package:flare_flutter/base/actor_component.dart';
import 'package:flare_flutter/base/actor_path.dart';
import 'package:flare_flutter/base/animation/interpolation/linear.dart';
import 'package:flare_flutter/base/animation/keyframe.dart';
import 'package:flare_flutter/base/path_point.dart';
import 'package:flare_flutter/flare.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('export', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final source = File(Platform.environment['CITY_FLR']!).readAsBytesSync();
    final actor = FlutterActor();
    await actor.load(ByteData.sublistView(source), rootBundle);
    final artboard = (actor.artboard! as FlutterActorArtboard)..initializeGraphics();
    final json = Exporter(artboard).export();
    File(Platform.environment['CITY_JSON']!).writeAsStringSync('${jsonEncode(json)}\n');
  });
}

/// One fill or stroke, with the moving parts that carry it, outermost first.
typedef Op = ({List<ActorComponent> movers, Map<String, dynamic> Function(Mat2D toLayer) draw});

class Exporter {
  Exporter(this.artboard) : animation = artboard.animations.single {
    for (final component in animation.animatedComponents) {
      final track = sample(component);
      if (track.values.any((values) => !listEquals(values, track.values.first))) {
        moving[artboard.components[component.componentIndex]!] = track;
      }
    }
    seek(0);
  }

  final FlutterActorArtboard artboard;
  final ActorAnimation animation;
  final moving = <ActorComponent, ({List<double> times, List<List<double>> values})>{};

  void seek(double time) {
    animation.apply(time, artboard, 1);
    artboard.advance(0);
  }

  /// The state of a component at each of its key times.
  ({List<double> times, List<List<double>> values}) sample(ComponentAnimation animated) {
    final keys = animated.properties.expand((property) => property!.keyFrames!);
    if (keys.any((key) => (key as KeyFrameWithInterpolation).interpolator is! LinearInterpolator)) {
      throw UnsupportedError('The header interpolates linearly between keys');
    }
    final times = {0.0, animation.duration, ...keys.map((key) => key!.time).where((time) => time < animation.duration)};
    final sorted = times.toList()..sort();
    final component = artboard.components[animated.componentIndex]!;
    return (
      times: sorted,
      values: [
        for (final time in sorted)
          () {
            seek(time);
            return switch (component) {
              ActorNode node => [...node.translation.values, node.rotation, node.scaleX, node.scaleY, node.opacity],
              ColorFill fill => [...fill.color, fill.opacity],
              ActorPaint paint => [paint.opacity],
              _ => throw UnsupportedError('Animated ${component.runtimeType}'),
            };
          }(),
      ],
    );
  }

  Map<String, dynamic> export() {
    final ops = [
      for (final drawable in artboard.drawableNodes)
        if (drawable.doesDraw) ...shapeOps(drawable as FlutterActorShape),
    ];
    return {
      'size': [artboard.width, artboard.height],
      'duration': animation.duration,
      'layers': [
        // The drawn sky starts 3 units from the left edge. Its colour goes behind everything, or iPad shows a gap.
        layer(
          shapes: [
            {
              'fill': 'deeffaff',
              'rect': [
                [0, 0],
                [artboard.width, artboard.height],
              ],
            },
          ],
        ),
        ...layers(ops, 0, Mat2D()),
      ],
    };
  }

  /// Splits [ops] at [depth] into runs that move together, keeping the drawing order.
  List<Map<String, dynamic>> layers(List<Op> ops, int depth, Mat2D parentFrame) {
    final result = <Map<String, dynamic>>[];
    for (var start = 0, end = 0; start < ops.length; start = end) {
      final mover = ops[start].movers.elementAtOrNull(depth);
      while (end < ops.length && ops[end].movers.elementAtOrNull(depth) == mover) {
        end++;
      }
      final run = ops.sublist(start, end);
      if (mover == null) {
        result.add(layer(shapes: draw(run, parentFrame)));
      } else {
        result.add(movingLayer(mover, run, depth, parentFrame));
      }
    }
    return result;
  }

  Map<String, dynamic> movingLayer(ActorComponent mover, List<Op> run, int depth, Mat2D parentFrame) {
    final (:times, :values) = moving[mover]!;
    final tracks = <String, List<double>>{};
    void track(String name, List<double> values) {
      if (values.any((value) => value != values.first)) {
        tracks[name] = values;
      }
    }

    var frame = parentFrame;
    var pivot = Vec2D();
    var angle = 0.0;
    if (mover is ActorNode) {
      final parent = Mat2D();
      Mat2D.multiply(parent, inverse(parentFrame), mover.parent!.worldTransform);
      final parentAngle = atan2(parent[1], parent[0]);
      final offsets = [for (final value in values) (value[0] - values[0][0], value[1] - values[0][1])];
      track('transform.translation.x', [for (final (x, y) in offsets) parent[0] * x + parent[2] * y]);
      track('transform.translation.y', [for (final (x, y) in offsets) parent[1] * x + parent[3] * y]);
      track('transform.rotation.z', [for (final value in values) parentAngle + value[2]]);
      track('transform.scale.x', [for (final value in values) value[3] / values[0][3]]);
      track('transform.scale.y', [for (final value in values) value[4] / values[0][4]]);
      track('opacity', [for (final value in values) value[5]]);
      // Rotation and scale turn around the part's own origin, so its layer sits there.
      if (tracks.keys.any((name) => name.contains('rotation') || name.contains('scale'))) {
        final world = Vec2D.fromValues(mover.worldTransform[4], mover.worldTransform[5]);
        pivot = Vec2D.transformMat2D(Vec2D(), world, inverse(parentFrame));
        angle = parentAngle + values[0][2];
        final local = Mat2D();
        Mat2D.fromRotation(local, angle);
        local[4] = pivot[0];
        local[5] = pivot[1];
        frame = Mat2D();
        Mat2D.multiply(frame, parentFrame, local);
      }
    } else if (mover is ColorFill) {
      // shapeOps draws the first colour beneath, so this layer only fades in the last one.
      final colors = [for (final value in values) hex(value, 1)];
      if (colors.any((color) => color != colors.first && color != colors.last)) {
        throw UnsupportedError('A fill that visits more than two colours');
      }
      track('opacity', [for (final color in colors) color == colors.first ? 0 : 1]);
    } else {
      track('opacity', [for (final value in values) value.single]);
    }

    final isLeaf = run.every((op) => op.movers.length == depth + 1);
    if (tracks.containsKey('opacity') && !(isLeaf && run.length == 1)) {
      throw UnsupportedError('Layer opacity equals paint opacity only for a single shape');
    }
    return layer(
      shapes: isLeaf ? draw(run, frame) : [],
      layers: isLeaf ? [] : layers(run, depth + 1, frame),
      position: [round(pivot[0]), round(pivot[1])],
      rotation: round(angle, 5),
      times: [for (final time in times) round(time / animation.duration, 5)],
      tracks: {
        for (final MapEntry(:key, :value) in tracks.entries) key: [for (final number in value) round(number, 4)],
      },
    );
  }

  Map<String, dynamic> layer({
    required List<Map<String, dynamic>> shapes,
    List<Map<String, dynamic>> layers = const [],
    List<num> position = const [0, 0],
    num rotation = 0,
    List<num> times = const [],
    Map<String, List<num>> tracks = const {},
  }) => {
    'shapes': shapes,
    'layers': layers,
    'position': position,
    'rotation': rotation,
    'times': times,
    'tracks': tracks,
  };

  List<Map<String, dynamic>> draw(List<Op> run, Mat2D frame) => [for (final op in run) op.draw(inverse(frame))];

  Iterable<Op> shapeOps(FlutterActorShape shape) sync* {
    final movers = <ActorComponent>[];
    var opacity = 1.0;
    for (ActorNode? node = shape; node != null; node = node.parent) {
      if (moving.containsKey(node)) {
        movers.insert(0, node);
      }
      final states = moving[node]?.values;
      if (states == null || states.every((state) => state[5] == states.first[5])) {
        opacity *= node.opacity; // Otherwise the layer's own track carries it.
      }
    }
    for (final paint in [...shape.fills.cast<ActorPaint>(), ...shape.strokes.cast<ActorPaint>()]) {
      if (paint is ColorStroke && paint.width == 0) {
        continue;
      }
      final values = moving[paint]?.values;
      if (paint is ColorFill && values != null) {
        // A linear change of colour equals the last colour fading in over the first.
        yield (movers: movers, draw: (toLayer) => {'fill': hex(values.first, opacity), ...path(shape, toLayer)});
        yield (
          movers: [...movers, paint],
          draw: (toLayer) => {'fill': hex(values.last, opacity), ...path(shape, toLayer)},
        );
      } else {
        final alpha = opacity * (values == null ? paint.opacity : 1);
        yield (
          movers: [...movers, if (values != null) paint],
          draw: (toLayer) => {...style(paint, alpha, toLayer), ...path(shape, toLayer)},
        );
      }
    }
  }

  Map<String, dynamic> style(ActorPaint paint, double opacity, Mat2D toLayer) => switch (paint) {
    ColorFill fill when fill.fillRule == FillRule.nonZero => {'fill': hex(fill.color, opacity)},
    ColorStroke stroke when !stroke.isTrimmed && stroke.cap == StrokeCap.butt && stroke.join == StrokeJoin.miter => {
      'stroke': hex(stroke.color, opacity),
      'width': round(stroke.width),
    },
    RadialGradientFill fill => {
      'gradient': {
        'center': point(fill.renderStart, toLayer),
        'radius': round(Vec2D.distance(fill.renderStart, fill.renderEnd)),
        'colors': [for (var i = 0; i < fill.colorStops.length; i += 5) hex(fill.colorStops.sublist(i, i + 4), opacity)],
        'locations': [for (var i = 4; i < fill.colorStops.length; i += 5) round(fill.colorStops[i], 4)],
      },
    },
    _ => throw UnsupportedError('Paint ${paint.runtimeType}'),
  };

  /// An upright rectangle as [[x, y], [width, height]]. Any other outline as [0, x, y] to move, [1, x, y] for a line,
  /// [2, six numbers] for a curve and [3] to close.
  Map<String, dynamic> path(FlutterActorShape shape, Mat2D toLayer) {
    final numbers = <num>[];
    for (final path in shape.paths.cast<FlutterPathPointsPath>()) {
      final transform = Mat2D();
      Mat2D.multiply(transform, toLayer, (path as ActorBasePath).pathTransform);
      final points = roundedCorners(path);
      if (points.isEmpty) {
        continue;
      }
      numbers.addAll([0, ...point(points.first.translation, transform)]);
      for (var i = 0; i < points.length - (path.isClosed ? 0 : 1); i++) {
        final from = points[i], to = points[(i + 1) % points.length];
        if (from is CubicPathPoint || to is CubicPathPoint) {
          numbers.addAll([
            2,
            ...point(from is CubicPathPoint ? from.outPoint : from.translation, transform),
            ...point(to is CubicPathPoint ? to.inPoint : to.translation, transform),
            ...point(to.translation, transform),
          ]);
        } else if (i < points.length - 1) {
          numbers.addAll([1, ...point(to.translation, transform)]); // Closing draws the last line.
        }
      }
      if (path.isClosed) {
        numbers.add(3);
      }
    }
    if (numbers case [
      0,
      final x,
      final y,
      1,
      final right,
      final top,
      1,
      final x2,
      final bottom,
      1,
      final left,
      _,
      3,
    ] when top == y && x2 == right && left == x) {
      return {
        'rect': [
          [x, y],
          [round(right - x + 0.0), round(bottom - y + 0.0)],
        ],
      };
    }
    return {'path': numbers};
  }

  /// Replaces each straight point that has a radius with two curve points, as FlutterPathPointsPath does.
  List<PathPoint> roundedCorners(FlutterPathPointsPath path) {
    final points = path.deformedPoints;
    final result = <PathPoint>[];
    PathPoint previous = points.last;
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final isEnd = !path.isClosed && (i == 0 || i == points.length - 1);
      if (point is! StraightPathPoint || point.radius <= 0 || isEnd) {
        result.add(previous = point);
        continue;
      }
      final next = points[(i + 1) % points.length];
      final corner = point.translation;
      final toPrevious = Vec2D.subtract(
        Vec2D(),
        previous is CubicPathPoint ? previous.outPoint : previous.translation,
        corner,
      );
      final toNext = Vec2D.subtract(Vec2D(), next is CubicPathPoint ? next.inPoint : next.translation, corner);
      final lengths = (Vec2D.length(toPrevious), Vec2D.length(toNext));
      final radius = min(lengths.$1, min(lengths.$2, point.radius));
      Vec2D along(Vec2D side, double length, double distance) =>
          Vec2D.scaleAndAdd(Vec2D(), corner, side, distance / length);
      final entry = along(toPrevious, lengths.$1, radius), exit = along(toNext, lengths.$2, radius);
      result.add(CubicPathPoint.fromValues(entry, entry, along(toPrevious, lengths.$1, radius * 0.45)));
      result.add(previous = CubicPathPoint.fromValues(exit, along(toNext, lengths.$2, radius * 0.45), exit));
    }
    return result;
  }
}

Mat2D inverse(Mat2D matrix) {
  final result = Mat2D();
  if (!Mat2D.invert(result, matrix)) {
    throw StateError('Singular transform');
  }
  return result;
}

List<num> point(Vec2D value, Mat2D transform) {
  final result = Vec2D.transformMat2D(Vec2D(), value, transform);
  return [round(result[0]), round(result[1])];
}

String hex(List<double> color, double opacity) => [
  color[0],
  color[1],
  color[2],
  color[3] * opacity,
].map((value) => (value.clamp(0, 1) * 255).round().toRadixString(16).padLeft(2, '0')).join();

/// Rounds for the file. Whole numbers lose their ".0".
num round(double value, [int digits = 2]) {
  final rounded = double.parse(value.toStringAsFixed(digits));
  return rounded == rounded.roundToDouble() ? rounded.toInt() : rounded;
}
