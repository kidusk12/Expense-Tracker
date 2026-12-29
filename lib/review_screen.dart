import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'splash.dart';

String shape(String body) => body
    .replaceAll(RegExp(r'https?://\S+'), '')
    .split(RegExp(r'\s+'))
    .where((word) => !RegExp(r'[A-Z0-9]').hasMatch(word))
    .join(' ');

String mask(String body) => body
    .replaceAllMapped(
        RegExp(r'(https?://[^\s/]+/)\S+'), (m) => '${m[1]}TEST')
    .replaceAll(RegExp(r'\d'), '1');

class ReviewScreen extends StatelessWidget {
  const ReviewScreen(this.rows, {super.key});

  final List<Map<String, Object?>> rows;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<Map<String, Object?>>>{};
    for (final r in rows) {
      final key = '${r['sender']}|${shape(r['body'] as String)}';
      groups.putIfAbsent(key, () => []).add(r);
    }
    final sorted = groups.values.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    return Scaffold(
      appBar: AppBar(title: logoTitle('${sorted.length} groups')),
      body: ListView.separated(
        itemCount: sorted.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, i) {
          final first = sorted[i].first;
          final sample = mask(first['body'] as String);
          return ListTile(
            title: Text('${sorted[i].length} × ${first['sender']}'),
            subtitle: Text(sample),
            onTap: () {
              Clipboard.setData(ClipboardData(text: sample));
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Copied')));
            },
          );
        },
      ),
    );
  }
}