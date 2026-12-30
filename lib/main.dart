import 'package:another_telephony/telephony.dart';
import 'package:flutter/material.dart';

import 'lock.dart';
import 'matching/transfer_matcher.dart';
import 'plan.dart';
import 'review_screen.dart';
import 'sms/sms_importer.dart';
import 'splash.dart';
import 'summary.dart';
import 'theme.dart';
import 'transactions_view.dart';

void main() => runApp(MaterialApp(
      title: 'Expense Tracker',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      builder: (context, child) => Lock(child: child!),
      home: const Splash(child: Home()),
    ));

String money(Object? cents) {
  if (cents == null) return '?';
  final c = cents as int;
  return '${c < 0 ? '-' : ''}${c.abs() ~/ 100}.'
      '${(c.abs() % 100).toString().padLeft(2, '0')}';
}

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  SmsImporter? importer;
  List<Map<String, Object?>> accounts = [], txns = [], review = [];
  String? error;
  bool busy = false, away = false, shown = false;
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    start().whenComplete(() => appReady.value = true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      away = true;
      setState(() => shown = false);
    }
    if (state == AppLifecycleState.resumed && away) {
      away = false;
      refresh();
    }
  }

  Future<void> start() async {
    try {
      final ok = await Telephony.instance.requestSmsPermissions ?? false;
      if (!ok) {
        setState(() => error = 'Allow SMS in App info, then reopen.');
        return;
      }
      importer = await SmsImporter.open();
      Telephony.instance.listenIncomingSms(
        onNewMessage: (m) async {
          await importer!.handle(m, await importer!.senders());
          await matchTransfers(importer!.db);
          await load();
        },
        onBackgroundMessage: onBackgroundSms,
      );
      await refresh();
    } catch (e) {
      setState(() => error = '$e');
    }
  }

  Future<void> refresh() async {
    if (importer == null || busy) return;
    setState(() => busy = true);
    try {
      await importer!.sync();
      await matchTransfers(importer!.db);
      await load();
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> load() async {
    final db = importer!.db;
    final a = await db.accountBalances();
    final t = await db.db.rawQuery(
        'SELECT t.*, a.provider, a.number, c.name AS category, '
        'x.id AS transfer_id, x.status AS transfer_status '
        'FROM transactions t '
        'JOIN accounts a ON a.id = t.account_id '
        'LEFT JOIN categories c ON c.id = t.category_id '
        "LEFT JOIN transfers x ON x.status != 'rejected' "
        'AND (x.out_txn_id = t.id OR x.in_txn_id = t.id) '
        'ORDER BY t.occurred_at DESC');
    final r = await db.reviewQueue();
    const notMine = {'2669', '7888'};
    if (mounted) {
      setState(() {
        accounts = a.where((x) => !notMine.contains(x['number'])).toList();
        txns = t.where((x) => !notMine.contains(x['number'])).toList();
        review = r;
      });
    }
  }

  String hide(Object? cents) => shown ? 'ETB ${money(cents)}' : '••••••';

  Widget accountsView() {
    final total = accounts.fold<int>(
        0, (sum, a) => sum + ((a['balance_cents'] as int?) ?? 0));
    return ListView(children: [
      Align(
        alignment: Alignment.centerRight,
        child: IconButton(
          onPressed: () => setState(() => shown = !shown),
          icon: Icon(shown ? Icons.visibility : Icons.visibility_off),
        ),
      ),
      ListTile(
        tileColor: Theme.of(context).colorScheme.primaryContainer,
        title: const Text('Total money'),
        trailing:
            Text(hide(total), style: Theme.of(context).textTheme.titleLarge),
      ),
      for (final a in accounts)
        ListTile(
          title: Text('${a['provider']} ${a['number']}'),
          trailing: Text(hide(a['balance_cents'])),
        ),
      if (review.isNotEmpty)
        ListTile(
          title: Text('Needs review (${review.length})'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => ReviewScreen(review))),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final db = importer?.db;
    final Widget body;
    if (db == null) {
      body = Center(child: Text(error ?? 'Loading…'));
    } else {
      body = switch (tab) {
        0 => SummaryView(txns, db),
        1 => TransactionsView(txns, db, load),
        2 => accountsView(),
        _ => PlanView(txns, db),
      };
    }
    return Scaffold(
      appBar: AppBar(
        title: logoTitle('Expense Tracker'),
        actions: [
          IconButton(onPressed: refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null && db != null) Text(error!),
        Expanded(child: body),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() {
          tab = i;
          shown = false;
        }),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.bar_chart), label: 'Summary'),
          NavigationDestination(icon: Icon(Icons.list), label: 'History'),
          NavigationDestination(
              icon: Icon(Icons.account_balance), label: 'Accounts'),
          NavigationDestination(icon: Icon(Icons.savings), label: 'Plan'),
        ],
      ),
    );
  }
}