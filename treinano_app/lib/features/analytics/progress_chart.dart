import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';

/// Linha de evolucao ao longo do tempo (carga ou volume).
///
/// O `ProgressChart.jsx` do React recebia sempre um array vazio — a tela de
/// Analytics tinha um `// Implementar histórico do exercício` no lugar dos
/// dados. Aqui os pontos vem do historico real de treinos.
class ProgressLineChart extends StatelessWidget {
  const ProgressLineChart({
    super.key,
    required this.points,
    this.unit = '',
    this.color,
  });

  final List<({DateTime x, double y})> points;
  final String unit;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tint = color ?? colors.accent;

    if (points.length < 2) {
      return Center(
        child: Text(
          'Dados insuficientes para o gráfico',
          style: TextStyle(color: colors.textMuted, fontSize: 13),
        ),
      );
    }

    final values = points.map((p) => p.y).toList();
    final minY = values.reduce((a, b) => a < b ? a : b);
    final maxY = values.reduce((a, b) => a > b ? a : b);
    final padding =
        (maxY - minY) == 0
            ? (maxY == 0 ? 1 : maxY * 0.1)
            : (maxY - minY) * 0.15;

    return LineChart(
      LineChartData(
        minY: (minY - padding).clamp(0, double.infinity),
        maxY: maxY + padding,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine:
              (_) => FlLine(
                color: colors.border,
                strokeWidth: 1,
                dashArray: const [4, 4],
              ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 38,
              getTitlesWidget: (value, meta) {
                if (value == meta.min || value == meta.max) {
                  return const SizedBox.shrink();
                }
                return Text(
                  Fmt.weight(value),
                  style: TextStyle(fontSize: 10, color: colors.textMuted),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: (points.length / 4).ceilToDouble().clamp(1, 1000),
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 || index >= points.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    Fmt.dayMonth(points[index].x),
                    style: TextStyle(fontSize: 10, color: colors.textMuted),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => colors.surfaceAlt,
            getTooltipItems:
                (spots) =>
                    spots.map((spot) {
                      final point = points[spot.x.round()];
                      return LineTooltipItem(
                        '${Fmt.weight(point.y)}${unit.isEmpty ? '' : ' $unit'}\n'
                        '${Fmt.date(point.x)}',
                        TextStyle(color: colors.text, fontSize: 12),
                      );
                    }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < points.length; i++)
                FlSpot(i.toDouble(), points[i].y),
            ],
            isCurved: true,
            curveSmoothness: 0.25,
            color: tint,
            barWidth: 3,
            dotData: FlDotData(
              show: points.length <= 14,
              getDotPainter:
                  (spot, _, __, ___) => FlDotCirclePainter(
                    radius: 3.5,
                    color: tint,
                    strokeWidth: 2,
                    strokeColor: colors.card,
                  ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  tint.withValues(alpha: 0.28),
                  tint.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Barras por dia da semana — usado no relatorio semanal.
class WeekBarChart extends StatelessWidget {
  const WeekBarChart({super.key, required this.minutesPerDay});

  /// 7 posicoes, de domingo a sabado.
  final List<int> minutesPerDay;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const labels = ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];
    final maxValue =
        minutesPerDay.isEmpty
            ? 0
            : minutesPerDay.reduce((a, b) => a > b ? a : b);

    return BarChart(
      BarChartData(
        maxY: (maxValue == 0 ? 10 : maxValue * 1.25).toDouble(),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 || index > 6) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    labels[index],
                    style: TextStyle(fontSize: 11, color: colors.textMuted),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => colors.surfaceAlt,
            getTooltipItem:
                (group, _, rod, __) => BarTooltipItem(
                  Fmt.minutes(rod.toY.round() * 60),
                  TextStyle(color: colors.text, fontSize: 12),
                ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < 7; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY:
                      (i < minutesPerDay.length ? minutesPerDay[i] : 0)
                          .toDouble(),
                  width: 18,
                  borderRadius: BorderRadius.circular(6),
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [colors.accent, AppColors.secondary],
                  ),
                  backDrawRodData: BackgroundBarChartRodData(
                    show: true,
                    toY: (maxValue == 0 ? 10 : maxValue * 1.25).toDouble(),
                    color: colors.surface,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
