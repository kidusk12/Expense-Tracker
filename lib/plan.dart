import 'dart:math';

import 'package:flutter/material.dart';

import 'db/app_database.dart';
import 'main.dart' show money;
import 'summary.dart';

class PlanView extends StatefulWidget {
  const PlanView(this.txns, this.db, {super.key});

  final List<Map<String, Object?>> txns;
  final AppDatabase db;

  @override
  State<PlanView> createState() => _PlanViewState();
}

class _PlanViewState extends State<PlanView> {
  List<Map<String, Object?>> budgets = [], plans = [], categories = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final db = widget.db.db;
    await db.execute('CREATE TABLE IF NOT EXISTS budgets '
        '(category TEXT PRIMARY KEY, cents INTEGER)');
    await db.execute('CREATE TABLE IF NOT EXISTS plans '
        '(id INTEGER PRIMARY KEY, name TEXT, cents INTEGER, due INTEGER)');
    final b = await db.query('budgets', orderBy: 'category');
    final p = await db.query('plans', orderBy: 'due');
    final c = await db.query('categories', orderBy: 'name');
    if (mounted) {
      setState(() {
        budgets = b;
        plans = p;
        categories = c;
      });
    }
  }

  Future<(String, int)?> ask(String title,
      {String name = '',
      int cents = 0,
      List<String> chips = const []}) async {
    final n = TextEditingController(text: name);
    final a = TextEditingController(text: cents == 0 ? '' : money(cents));
    return showDialog<(String, int)>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, children: [
              for (final chip in chips)
                ActionChip(label: Text(chip), onPressed: () => n.text = chip),
            ]),
            TextField(
                controller: n,
                decoration: const InputDecoration(labelText: 'Name')),
            TextField(
                controller: a,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'ETB')),
          ]),
        ),
        actions: [
          if (cents > 0)
            TextButton(
                onPressed: () => Navigator.pop(context, (name, 0)),
                child: const Text('Delete')),
          TextButton(
              onPressed: () {
                final value = double.tryParse(a.text.trim());
                if (n.text.trim().isEmpty || value == null || value <= 0) {
                  return;
                }
                Navigator.pop(
                    context, (n.text.trim(), (value * 100).round()));
              },
              child: const Text('Save')),
        ],
      ),
    );
  }

  Future<void> editBudget([Map<String, Object?>? b]) async {
    final result = await ask('Weekly budget',
        name: '${b?['category'] ?? ''}',
        cents: (b?['cents'] as int?) ?? 0,
        chips: [for (final c in categories) '${c['name']}']);
    if (result == null) return;
    final (name, cents) = result;
    final db = widget.db.db;
    if (b != null) {
      await db.delete('budgets',
          where: 'category = ?', whereArgs: [b['category']]);
    }
    if (cents > 0) {
      await db.rawInsert(
          'INSERT OR IGNORE INTO categories (name) VALUES (?)', [name]);
      await db.rawInsert(
          'INSERT OR REPLACE INTO budgets VALUES (?, ?)', [name, cents]);
    }
    await load();
  }

  Future<void> editPlan([Map<String, Object?>? p]) async {
    final result = await ask('Planned payment',
        name: '${p?['name'] ?? ''}', cents: (p?['cents'] as int?) ?? 0);
    if (result == null || !mounted) return;
    final (name, cents) = result;
    final db = widget.db.db;
    if (cents == 0) {
      await db.delete('plans', where: 'id = ?', whereArgs: [p!['id']]);
    } else {
      final now = DateTime.now();
      final date = await showDatePicker(
        context: context,
        initialDate: p == null
            ? now
            : DateTime.fromMillisecondsSinceEpoch(p['due'] as int),
        firstDate: DateTime(now.year - 1),
        lastDate: DateTime(now.year + 3),
      );
      if (date == null) return;
      final values = {
        'name': name,
        'cents': cents,
        'due': date.millisecondsSinceEpoch,
      };
      if (p == null) {
        await db.insert('plans', values);
      } else {
        await db.update('plans', values,
            where: 'id = ?', whereArgs: [p['id']]);
      }
    }
    await load();
  }

  Widget header(String title, VoidCallback add) => Row(children: [
        Expanded(
            child:
                Text(title, style: Theme.of(context).textTheme.titleLarge)),
        IconButton(onPressed: add, icon: const Icon(Icons.add)),
      ]);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final to = DateTime(from.year, from.month, from.day + 7);
    final spent = summarize(widget.txns, from, to).byCategory;
    var needed = 0;
    for (final b in budgets) {
      needed += max(0, (b['cents'] as int) - (spent[b['category']] ?? 0));
    }
    for (final p in plans) {
      if ((p['due'] as int) < to.millisecondsSinceEpoch) {
        needed += p['cents'] as int;
      }
    }
    final unnamed = widget.txns
        .where((t) =>
            t['direction'] == 'outgoing' &&
            !isTransfer(t) &&
            t['category_id'] == null &&
            (t['occurred_at'] as int) >= from.millisecondsSinceEpoch)
        .length;
    return ListView(padding: const EdgeInsets.all(12), children: [
      ListTile(
        title: const Text('Still needed this week'),
        trailing: Text('ETB ${money(needed)}',
            style: Theme.of(context).textTheme.titleLarge),
      ),
      if (unnamed > 0)
        ListTile(
          leading: const Icon(Icons.label_important_outline),
          title: Text('$unnamed payments need a category'),
        ),
      header('Weekly budget', editBudget),
      for (final b in budgets)
        Builder(builder: (context) {
          final limit = b['cents'] as int;
          final used = spent[b['category']] ?? 0;
          final over = used > limit;
          final color =
              over ? const Color(0xFFE5484D) : const Color(0xFF2BB58A);
          return Card(
            child: InkWell(
              onTap: () => editBudget(b),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Row(children: [
                    Expanded(child: Text('${b['category']}')),
                    Text(
                        over
                            ? '+${money(used - limit)}'
                            : '${money(limit - used)} left',
                        style: TextStyle(color: color)),
                  ]),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                      value: min(1, used / limit),
                      color: color,
                      minHeight: 12),
                  const SizedBox(height: 4),
                  Text('${money(used)} of ${money(limit)}'),
                ]),
              ),
            ),
          );
        }),
      header('Planned payments', editPlan),
      for (final p in plans)
        Builder(builder: (context) {
          final due = DateTime.fromMillisecondsSinceEpoch(p['due'] as int);
          return ListTile(
            title: Text('${p['name']}'),
            subtitle: Text('${due.day}/${due.month}/${due.year}'),
            trailing: Text('ETB ${money(p['cents'])}'),
            onTap: () => editPlan(p),
          );
        }),
    ]);
  }
}