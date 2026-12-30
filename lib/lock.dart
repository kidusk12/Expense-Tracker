import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

class Lock extends StatefulWidget {
  const Lock({super.key, required this.child});

  final Widget child;

  @override
  State<Lock> createState() => _LockState();
}

class _LockState extends State<Lock> with WidgetsBindingObserver {
  final auth = LocalAuthentication();
  bool locked = true, opened = false, asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unlock();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !asking) {
      setState(() => locked = true);
    }
  }

  Future<void> unlock() async {
    if (asking) return;
    asking = true;
    var ok = false;
    try {
      ok = !await auth.isDeviceSupported() ||
          await auth.authenticate(localizedReason: 'Unlock Expense Tracker');
    } catch (_) {}
    asking = false;
    if (ok && mounted) {
      setState(() {
        locked = false;
        opened = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        if (opened) widget.child,
        if (locked)
          Scaffold(
            body: Center(
              child: FilledButton.icon(
                onPressed: unlock,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Unlock'),
              ),
            ),
          ),
      ]);
}