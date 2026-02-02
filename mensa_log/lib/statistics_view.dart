import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:collection/collection.dart';

class _DataPoint {
  final DateTime time;
  final double fullness;

  _DataPoint(this.time, this.fullness);
}

class StatisticsView extends StatefulWidget {
  final List<List<dynamic>> csvData;

  const StatisticsView({super.key, required this.csvData});

  @override
  State<StatisticsView> createState() => _StatisticsViewState();
}

class _StatisticsViewState extends State<StatisticsView> {
  late List<_DataPoint> _dataPoints;

  @override
  void initState() {
    super.initState();
    _dataPoints = _parseData();
  }

  @override
  void didUpdateWidget(StatisticsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.csvData != oldWidget.csvData) {
      setState(() {
        _dataPoints = _parseData();
      });
    }
  }

  List<_DataPoint> _parseData() {
    final points = <_DataPoint>[];
    // Skip header row
    for (var i = 1; i < widget.csvData.length; i++) {
      final row = widget.csvData[i];
      try {
        if (row.length >= 3) {
          final date = DateTime.parse('${row[0]} ${row[1]}');
          final fullnessStr = row[2].toString().toLowerCase();
          double? fullness;
          if (fullnessStr == 'low') {
            fullness = 1;
          } else if (fullnessStr == 'medium') {
            fullness = 2;
          } else if (fullnessStr == 'high') {
            fullness = 3;
          }
          if (fullness != null) {
            points.add(_DataPoint(date, fullness));
          }
        }
      } catch (e) {
        // Ignore rows that can't be parsed
      }
    }
    return points;
  }

  double _calculateMean(List<double> values) {
    if (values.isEmpty) return 0;
    return values.sum / values.length;
  }

  Map<int, double> _getMeanBy(int Function(_DataPoint) keySelector) {
    final grouped = groupBy(_dataPoints, keySelector);
    return grouped.map((key, points) {
      final values = points.map((p) => p.fullness).toList();
      return MapEntry(key, _calculateMean(values));
    });
  }

  Widget _buildBubbleHeatmapChart() {
    if (_dataPoints.isEmpty) {
      return Container();
    }

    final counts = <int, Map<int, int>>{};
    int maxCount = 0;

    for (final p in _dataPoints) {
      final timeInterval = p.time.hour * 4 + (p.time.minute / 15).floor();
      final fullnessLevel = p.fullness.toInt();

      counts.putIfAbsent(timeInterval, () => {});
      counts[timeInterval]!.putIfAbsent(fullnessLevel, () => 0);
      final newCount = counts[timeInterval]![fullnessLevel]! + 1;
      counts[timeInterval]![fullnessLevel] = newCount;
      if (newCount > maxCount) {
        maxCount = newCount;
      }
    }

    final timeIntervals = _dataPoints
        .map((p) => p.time.hour * 4 + (p.time.minute / 15).floor())
        .toList();
    if (timeIntervals.isEmpty) {
      return Container();
    }
    final minTimeInterval = timeIntervals.reduce(math.min);
    final maxTimeInterval = timeIntervals.reduce(math.max);

    final List<String> yLabels = ['High', 'Medium', 'Low'];

    return Card(
      elevation: 4,
      margin: const EdgeInsets.symmetric(vertical: 10.0),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Fullness Distribution by Time (15-min intervals)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            LayoutBuilder(builder: (context, constraints) {
              final availableWidth = constraints.maxWidth - 50; // For y-label
              final numIntervals = maxTimeInterval - minTimeInterval + 1;

              if (numIntervals <= 0) return Container();

              double cellWidth = availableWidth / numIntervals;
              const double minCellWidth = 30.0;

              bool scrollable = false;
              if (cellWidth < minCellWidth) {
                cellWidth = minCellWidth;
                scrollable = true;
              }

              final chartContent = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Rows for High, Medium, Low
                  for (int fullness = 3; fullness >= 1; fullness--)
                    Row(
                      children: [
                        SizedBox(width: 50, child: Text(yLabels[3 - fullness])),
                        for (int t = minTimeInterval; t <= maxTimeInterval; t++)
                          SizedBox(
                            width: cellWidth,
                            height: cellWidth, // make it square
                            child: Center(
                              child: Container(
                                width: maxCount == 0
                                    ? 0
                                    : (counts[t]?[fullness] ?? 0) /
                                        maxCount *
                                        (cellWidth * 0.9),
                                height: maxCount == 0
                                    ? 0
                                    : (counts[t]?[fullness] ?? 0) /
                                        maxCount *
                                        (cellWidth * 0.9),
                                decoration: const BoxDecoration(
                                  color: Colors.blue,
                                  shape: BoxShape.rectangle,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  const Divider(),
                  // X-axis labels
                  Row(
                    children: [
                      const SizedBox(width: 50),
                      for (int t = minTimeInterval; t <= maxTimeInterval; t++)
                        SizedBox(
                          width: cellWidth,
                          height: 40,
                          child: Center(
                            child: RotatedBox(
                              quarterTurns: 3,
                              child: Text(
                                '${(t ~/ 4).toString().padLeft(2, '0')}:${((t % 4) * 15).toString().padLeft(2, '0')}',
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );

              if (scrollable) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: chartContent,
                );
              } else {
                return chartContent;
              }
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_dataPoints.isEmpty) {
      return const Center(
        child: Text('Not enough data to display statistics.'),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(8.0),
      children: [
        _buildChart(
          'Mean Fullness by Month',
          _getMeanBy((p) => p.time.month),
          (value) {
            const months = [
              'Jan',
              'Feb',
              'Mar',
              'Apr',
              'May',
              'Jun',
              'Jul',
              'Aug',
              'Sep',
              'Oct',
              'Nov',
              'Dec'
            ];
            return months[value.toInt() - 1];
          },
        ),
        _buildChart(
          'Mean Fullness by Day of Month',
          _getMeanBy((p) => p.time.day),
          (value) => value.toInt().toString(),
        ),
        _buildChart(
          'Mean Fullness by Weekday',
          _getMeanBy((p) => p.time.weekday),
          (value) {
            const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
            return days[value.toInt() - 1];
          },
        ),
        _buildBubbleHeatmapChart(),
      ],
    );
  }

  Widget _buildChart(String title, Map<int, double> data,
      String Function(double) bottomTitleFormatter) {
    final sortedEntries =
        data.entries.sorted((a, b) => a.key.compareTo(b.key));

    return Card(
      elevation: 4,
      margin: const EdgeInsets.symmetric(vertical: 10.0),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: 3,
                  barTouchData: BarTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          return Text(bottomTitleFormatter(value),
                              style: const TextStyle(fontSize: 10));
                        },
                        reservedSize: 30,
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          String text;
                          if (value == 1) {
                            text = 'Low';
                          } else if (value == 2) {
                            text = 'Medium';
                          } else if (value == 3) {
                            text = 'High';
                          } else {
                            return Container();
                          }
                          return Text(text,
                              style: const TextStyle(fontSize: 10));
                        },
                        reservedSize: 40,
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: sortedEntries.map((entry) {
                    return BarChartGroupData(
                      x: entry.key,
                      barRods: [
                        BarChartRodData(
                          toY: entry.value,
                          color: Colors.lightBlue,
                          width: 16,
                        )
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
