import 'package:material_ui/material_ui.dart';

import '../data/mistake_store.dart';

class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key, required this.store});

  final MistakeStore store;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  bool usb = false;
  String? result;

  Future<void> synchronize() async {
    final saved = await widget.store.sync(usb: usb);
    if (!mounted) return;
    setState(() {
      result = saved ? 'Records are up to date.' : 'The server could not be reached. Your changes are saved on this device.';
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final store = widget.store;
      return Scaffold(
        appBar: AppBar(title: const Text('Sync records')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.storage_outlined),
                      title: Text(
                        '${store.records.length} saved on this device',
                      ),
                      subtitle: Text(
                        '${store.pendingCount} changes waiting to sync',
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Connect to your laptop',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Emulator')),
                      ButtonSegment(value: true, label: Text('USB phone')),
                    ],
                    selected: {usb},
                    onSelectionChanged: store.busy
                        ? null
                        : (selected) => setState(() {
                            usb = selected.single;
                            result = null;
                          }),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    usb
                        ? 'Start the LearnLoop server on your laptop and run adb reverse tcp:8765 tcp:8765.'
                        : 'Start the LearnLoop server on the laptop running the emulator.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: store.busy ? null : synchronize,
                    icon: const Icon(Icons.sync),
                    label: Text(store.busy ? 'Syncing…' : 'Sync now'),
                  ),
                  if (result case final message?) ...[
                    const SizedBox(height: 12),
                    Semantics(liveRegion: true, child: Text(message)),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
