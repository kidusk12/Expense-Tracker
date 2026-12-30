import 'dart:math';

import 'package:flutter/material.dart';

import 'account_graph.dart';
import 'db/app_database.dart';
import 'main.dart' show money;

typedef Summary = ({int income, int expenses, Map<String, int> byCategory});

bool isTransfer(Map<String, Object?> t) =>
    t['transfer_status'] == 'confirmed' || t['manual_transfer'] == 1;

Summary summarize(
    List<Map<String, Object?>> rows, DateTime from, DateTime to) {
  var income = 0, expenses = 0;
  final byCategory = <String, int>{};
  void spend(String name, int cents) {
    if (cents == 0) return;
    expenses += cents;
    byCategory[name] = (byCategory[name] ?? 0) + cents;
  }

  for (final t in rows) {
    final time =
        DateTime.fromMillisecondsSinceEpoch(t['occurred_at'] as int);
    if (time.isBefore(from) || !time.isBefore(to)) continue;
    spend('Fees', t['fee_cents'] as int);
    if (isTransfer(t)) continue;
    final amount = t['amount_cents'] as int;
    if (t['direction'] == 'incoming') {
      income += amount;
    } else {
      spend('${t['category'] ?? 'Uncategorized'}', amount);
    }
  }
  return (income: income, expenses: expenses, byCategory: byCategory);
}

const graphColors = [
  Color(0xFF2F6BFF),
  Color(0xFFFF9500),
  Color(0xFF9B4DFF),
  Color(0xFFFFD60A),
  Color(0xFF00C2FF),
  Color(0xFFB7794A),
  Color(0xFF8E9AAF),
];

class SummaryView extends StatefulWidget {
  const SummaryView(this.txns, this.db, {super.key});

  final List<Map<String, Object?>> txns;
  final AppDatabase db;

  @override
  State<SummaryView> createState() => _SummaryViewState();
}

class _SummaryViewState extends State<SummaryView> {
  String mode = 'Week';
  late DateTime date = today;
  bool shown = false, calendar = false;
  Map<String, int> limits = {};

  DateTime get today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  DateTime add(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days);

  @override
  void initState() {
    super.initState();
    loadLimits();
  }

  Future<void> loadLimits() async {
    await widget.db.db.execute('CREATE TABLE IF NOT EXISTS budgets '
        '(category TEXT PRIMARY KEY, cents INTEGER)');
    final rows = await widget.db.db.query('budgets');
    if (mounted) {
      setState(() => limits = {
            for (final r in rows)
              r['category'] as String: r['cents'] as int
          });
    }
  }

  void step(int by) {
    var next = mode == 'Month'
        ? DateTime(date.year, date.month + by)
        : add(date, mode == 'Week' ? by * 7 : by);
    if (next.isAfter(today)) next = today;
    setState(() => date = next);
  }

  String amount(int cents) => shown ? 'ETB ${money(cents)}' : '••••••';

  @override
  Widget build(BuildContext context) {
    final monday = add(date, 1 - date.weekday);
    final (from, to) = switch (mode) {
      'Day' => (date, add(date, 1)),
      'Week' => (monday, add(monday, 7)),
      _ => (
          DateTime(date.year, date.month),
          DateTime(date.year, date.month + 1)
        ),
    };
    final s = summarize(widget.txns, from, to);
    final list = s.byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final names = {
      'Fees',
      'Uncategorized',
      for (final t in widget.txns)
        if (t['category'] != null) '${t['category']}',
    }.toList()
      ..sort();
    Color colorFor(String name) =>
        graphColors[max(0, names.indexOf(name)) % graphColors.length];

    final c = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final last = add(to, -1);
    final title = mode == 'Day'
        ? '${date.day}/${date.month}/${date.year}'
        : mode == 'Week'
            ? '${from.day}/${from.month} – ${last.day}/${last.month}'
            : '${date.month}/${date.year}';

    final days = [
      for (var i = 0; i < 7; i++)
        summarize(widget.txns, add(monday, i), add(monday, i + 1)).expenses
    ];
    final top = max(1, days.reduce(max));
    final passed = min(7, max(1, today.difference(monday).inDays + 1));
    final average = days.fold(0, (a, b) => a + b) ~/ passed;

    return ListView(padding: const EdgeInsets.all(12), children: [
      SegmentedButton<String>(
        segments: [
          for (final m in ['Day', 'Week', 'Month'])
            ButtonSegment(value: m, label: Text(m)),
        ],
        selected: {mode},
        onSelectionChanged: (v) => setState(() => mode = v.first),
      ),
      Row(children: [
        IconButton(
            onPressed: () => step(-1), icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: TextButton.icon(
            onPressed: () => setState(() => calendar = !calendar),
            icon: const Icon(Icons.calendar_month),
            label: Text(title),
          ),
        ),
        IconButton(
            onPressed: to.isAfter(today) ? null : () => step(1),
            icon: const Icon(Icons.chevron_right)),
      ]),
      if (calendar)
        Card(
          child: CalendarDatePicker(
            initialDate: date,
            firstDate: DateTime(2015),
            lastDate: today,
            onDateChanged: (d) => setState(() {
              date = d;
              calendar = false;
            }),
          ),
        ),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: c.primaryContainer.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Text('Spent'),
                    IconButton(
                      onPressed: () => setState(() => shown = !shown),
                      icon: Icon(shown
                          ? Icons.visibility
                          : Icons.visibility_off),
                    ),
                  ]),
                  FittedBox(
                      child: Text(amount(s.expenses),
                          style: text.headlineMedium)),
                  const SizedBox(height: 8),
                  Text('Income ${amount(s.income)}', style: text.bodySmall),
                ]),
          ),
          const SizedBox(width: 20),
          CustomPaint(
            size: const Size.square(105),
            painter: _Donut([
              for (final e in list)
                (e.value / s.expenses, colorFor(e.key))
            ]),
          ),
          const SizedBox(width: 8),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Wrap(spacing: 14, runSpacing: 6, children: [
          for (final e in list)
            Row(mainAxisSize: MainAxisSize.min, children: [
              CircleAvatar(radius: 6, backgroundColor: colorFor(e.key)),
              const SizedBox(width: 6),
              Text('${e.key} ${money(e.value)}'),
            ]),
        ]),
      ),
      if (mode != 'Month')
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(amount(average), style: text.headlineSmall),
                  const Text('Daily average'),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 150,
                    child: Stack(children: [
                      Row(children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: add(monday, i).isAfter(today)
                                  ? null
                                  : () => setState(() {
                                        date = add(monday, i);
                                        mode = 'Day';
                                      }),
                              child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Container(
                                      width: 20,
                                      height: 120 * days[i] / top,
                                      decoration: BoxDecoration(
                                        color: graphColors[1].withValues(
                                            alpha: mode == 'Day' &&
                                                    date.weekday != i + 1
                                                ? 0.35
                                                : 1),
                                        borderRadius:
                                            BorderRadius.circular(10),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    SizedBox(
                                        height: 20,
                                        child: Text('MTWTFSS'[i])),
                                  ]),
                            ),
                          ),
                      ]),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 24 + 120 * average / top,
                        child: Container(height: 1, color: c.outline),
                      ),
                    ]),
                  ),
                ]),
          ),
        ),
      AccountGraph(
          widget.txns, from, to, mode == 'Week' ? limits : const {}, colorFor),
    ]);
  }
}

class _Donut extends CustomPainter {
  _Donut(this.parts);

  final List<(double, Color)> parts;

  @override
  void paint(Canvas canvas, Size size) {
    var start = -pi / 2;
    for (final (share, color) in parts) {
      canvas.drawArc(
          Offset.zero & size,
          start,
          share * 2 * pi,
          false,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 18);
      start += share * 2 * pi;
    }
  }

  @override
  bool shouldRepaint(_Donut old) => true;
}