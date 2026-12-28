import 'package:another_telephony/telephony.dart';
import 'package:flutter/material.dart';

import 'sms/sms_importer.dart';

void main() => runApp(const MaterialApp(
      title: 'Expense Tracker',
      debugShowCheckedModeBanner: false,
      home: Home(),
    ));

String money(Object? cents) {
  if (cents == null) return '?';
  final c = cents as int;
  return '${c ~/ 100}.${(c % 100).toString().padLeft(2, '0')}';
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
  bool busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> start() async {
    try {
      final ok = await Telephony.instance.requestSmsPermissions ?? false;
      if (!ok) {
        setState(() => error = 'SMS permission denied. Open App info, tap ⋮, '
            'Allow restricted settings, allow SMS, then reopen.');
        return;
      }
      importer = await SmsImporter.open();
      Telephony.instance.listenIncomingSms(
        onNewMessage: (m) async {
          await importer!.handle(m, await importer!.senders());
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
        'SELECT t.*, a.provider, a.number FROM transactions t '
        'JOIN accounts a ON a.id = t.account_id ORDER BY t.occurred_at DESC');
    final r = await db.reviewQueue();
    if (mounted) {
      setState(() {
        accounts = a;
        txns = t;
        review = r;
      });
    }
  }

  Future<void> addSender() async {
    if (importer == null) return;
    final messages =
        await Telephony.instance.getInboxSms(columns: [SmsColumn.ADDRESS]);
    final names = messages.map((m) => m.address).whereType<String>().toSet()
        .toList()
      ..sort();
    if (!mounted) return;
    var typed = '';
    final name = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) {
        final shown = names
            .where((n) => n.toLowerCase().contains(typed.toLowerCase()))
            .toList();
        return AlertDialog(
          title: const Text('Choose sender'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(children: [
              TextField(
                decoration:
                    const InputDecoration(hintText: 'Search or type a name'),
                onChanged: (v) => update(() => typed = v),
              ),
              Expanded(
                child: ListView(children: [
                  if (typed.trim().isNotEmpty)
                    ListTile(
                      title: Text('Use "$typed"'),
                      onTap: () => Navigator.pop(context, typed),
                    ),
                  for (final n in shown)
                    ListTile(
                      title: Text(n),
                      onTap: () => Navigator.pop(context, n),
                    ),
                ]),
              ),
            ]),
          ),
        );
      }),
    );
    if (name == null || !mounted) return;
    final format = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('What is "$name"?'),
        children: [
          for (final f in ['CBE', 'Telebirr', 'Other'])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, f),
              child: Text(f),
            ),
        ],
      ),
    );
    if (format == null) return;
    await importer!.addSender(name, format);
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Tracker'),
        actions: [
          IconButton(onPressed: refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: addSender,
        label: const Text('Add sender'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 90),
        children: [
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Padding(padding: const EdgeInsets.all(16), child: Text(error!)),
          for (final a in accounts)
            ListTile(
              title: Text('${a['provider']} ${a['number']}'),
              trailing: Text('ETB ${money(a['balance_cents'])}'),
            ),
          if (review.isNotEmpty)
            ExpansionTile(
              title: Text('Needs review (${review.length})'),
              children: [
                for (final r in review)
                  ListTile(
                    title: Text(r['body'] as String),
                    subtitle: Text('${r['error']}'),
                  ),
              ],
            ),
          const Divider(),
          for (final t in txns)
            ListTile(
              title: Text(
                  '${t['direction'] == 'incoming' ? '+' : '-'}'
                  '${money(t['amount_cents'])}'),
              subtitle: Text('${t['provider']} · fee ${money(t['fee_cents'])}\n'
                  '${DateTime.fromMillisecondsSinceEpoch(t['occurred_at'] as int).toString().substring(0, 16)}'),
              isThreeLine: true,
            ),
        ],
      ),
    );
  }
}