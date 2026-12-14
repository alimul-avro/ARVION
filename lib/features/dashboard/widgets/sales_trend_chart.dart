import 'package:flutter/material.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/money.dart';

/// Area chart used on the dashboard, drawn with a [CustomPainter] so it matches
/// the approved design exactly (smooth line, soft gradient fill, light grid)
/// without pulling in a charting dependency.
class SalesTrendChart extends StatelessWidget {
  const SalesTrendChart({
    super.key,
    required this.points,
    required this.symbol,
    this.height = 190,
  });

  final List<MapEntry<DateTime, int>> points;
  final String symbol;
  final double height;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            '—',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: palette.textDisabled),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: height,
          child: CustomPaint(
            painter: _TrendPainter(
              points: points,
              line: palette.chartLine,
              fillTop: palette.chartLine.withValues(alpha: palette.isDark ? 0.34 : 0.26),
              fillBottom: palette.chartLine.withValues(alpha: 0.0),
              grid: palette.divider,
              label: palette.textDisabled,
              symbol: symbol,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(_label(points.first.key), style: Theme.of(context).textTheme.labelSmall),
            if (points.length > 2)
              Text(
                _label(points[points.length ~/ 2].key),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            Text(_label(points.last.key), style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ],
    );
  }

  String _label(DateTime date) => DateFormats.date(date);
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.points,
    required this.line,
    required this.fillTop,
    required this.fillBottom,
    required this.grid,
    required this.label,
    required this.symbol,
  });

  final List<MapEntry<DateTime, int>> points;
  final Color line;
  final Color fillTop;
  final Color fillBottom;
  final Color grid;
  final Color label;
  final String symbol;

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPadding = 6;
    const double bottomPadding = 14;
    final double chartHeight = size.height - bottomPadding;

    final Paint gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final double y = chartHeight * (i / 3);
      canvas.drawLine(Offset(leftPadding, y), Offset(size.width, y), gridPaint);
    }

    int maxValue = 0;
    for (final MapEntry<DateTime, int> point in points) {
      if (point.value > maxValue) maxValue = point.value;
    }
    if (maxValue <= 0) maxValue = 1;

    final double stepX = points.length == 1
        ? 0
        : (size.width - leftPadding) / (points.length - 1);

    Offset positionFor(int index) {
      final int value = points[index].value;
      final double x = leftPadding + stepX * index;
      final double normalized = (value / maxValue).clamp(0.0, 1.0);
      final double y = chartHeight - (normalized * (chartHeight - 12)) - 4;
      return Offset(x, y);
    }

    final Path linePath = Path();
    final List<Offset> offsets = <Offset>[
      for (int i = 0; i < points.length; i++) positionFor(i),
    ];
    linePath.moveTo(offsets.first.dx, offsets.first.dy);
    for (int i = 1; i < offsets.length; i++) {
      final Offset previous = offsets[i - 1];
      final Offset current = offsets[i];
      final double midX = (previous.dx + current.dx) / 2;
      linePath.cubicTo(midX, previous.dy, midX, current.dy, current.dx, current.dy);
    }

    final Path fillPath = Path.from(linePath)
      ..lineTo(offsets.last.dx, chartHeight)
      ..lineTo(offsets.first.dx, chartHeight)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[fillTop, fillBottom],
        ).createShader(Rect.fromLTWH(0, 0, size.width, chartHeight)),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    final Offset last = offsets.last;
    canvas.drawCircle(last, 4.5, Paint()..color = Colors.white);
    canvas.drawCircle(last, 3.2, Paint()..color = line);

    final TextPainter maxLabel = TextPainter(
      text: TextSpan(
        text: MoneyFormat.compact(maxValue, symbol: symbol),
        style: TextStyle(fontSize: 9.5, color: label, fontFamily: 'ArvionSans'),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    maxLabel.paint(canvas, const Offset(leftPadding, 0));
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.line != line ||
      oldDelegate.fillTop != fillTop;
}
