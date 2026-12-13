import 'package:material_ui/material_ui.dart';

import '../data/mistake_store.dart';
import 'sync_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.store});
  final MistakeStore store;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int tab = 0;
  String query = '';
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String? revealed;

  MistakeStore get store => widget.store;

  void edit([Mistake? record]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MistakeForm(store: store, record: record),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: const Text('LearnLoop'),
        actions: [
          IconButton(
            tooltip: 'Sync settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => SyncScreen(store: store)),
            ),
            icon: const Icon(Icons.cloud_sync_outlined),
          ),
        ],
        bottom: store.busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: switch (tab) {
              0 => overview(),
              1 => library(),
              2 => review(),
              _ => progress(),
            },
          ),
        ),
      ),
      floatingActionButton: tab < 2
          ? FloatingActionButton.extended(
              onPressed: store.busy ? null : () => edit(),
              icon: const Icon(Icons.add),
              label: const Text('Log a mistake'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) => setState(() {
          tab = index;
          revealed = null;
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.book_outlined),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            label: 'Review',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            label: 'Progress',
          ),
        ],
      ),
    ),
  );

  Widget page(String title, List<Widget> children) => ListView(
    key: ValueKey(title),
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 100),
    children: [
      Text(title, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 16),
      ...children,
    ],
  );

  Widget overview() => page('Today', [
    ReviewMeter(total: store.records.length, due: store.due.length),
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: store.due.isEmpty ? null : () => setState(() => tab = 2),
      icon: const Icon(Icons.play_arrow),
      label: const Text('Start review'),
    ),
    const SizedBox(height: 16),
    ListTile(
      leading: Icon(
        store.pendingCount == 0
            ? Icons.storage_outlined
            : Icons.cloud_upload_outlined,
      ),
      title: Text(
        store.pendingCount == 0
            ? 'Records available on this device'
            : '${store.pendingCount} changes waiting to sync',
      ),
      subtitle: const Text('Use the sync button when the server is available.'),
    ),
  ]);

  Widget library() {
    final matches = store.records.where(
      (record) => '${record.subject} ${record.prompt} ${record.correction}'
          .toLowerCase()
          .contains(query),
    );
    return page('Mistake Library', [
      TextField(
        controller: search,
        onChanged: (value) =>
            setState(() => query = value.trim().toLowerCase()),
        decoration: const InputDecoration(
          labelText: 'Search mistakes',
          prefixIcon: Icon(Icons.search),
        ),
      ),
      const SizedBox(height: 16),
      if (matches.isEmpty)
        Text(
          store.records.isEmpty
              ? 'Log your first mistake to build your library.'
              : 'No mistakes match your search.',
        ),
      for (final mistake in matches)
        Card(
          child: ListTile(
            leading: const Icon(Icons.bookmark_outline),
            title: Text(
              mistake.prompt,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(mistake.subject),
            trailing: const Icon(Icons.chevron_right),
            onTap: store.busy ? null : () => edit(mistake),
          ),
        ),
    ]);
  }

  Widget review() {
    if (store.due.isEmpty) {
      return page('Review', [
        const Text('You have no mistakes due for review.'),
      ]);
    }
    final mistake = store.due.first;
    final show = revealed == mistake.id;
    return page('Review', [
      Text(
        '${store.due.length} due',
        style: Theme.of(context).textTheme.labelLarge,
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mistake.subject,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 10),
              Text(
                mistake.prompt,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (show) ...[
                const Divider(height: 32),
                const Text('Correction'),
                const SizedBox(height: 6),
                Text(mistake.correction),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (!show)
        FilledButton(
          onPressed: () => setState(() => revealed = mistake.id),
          child: const Text('Reveal correction'),
        )
      else ...[
        FilledButton(
          onPressed: store.busy ? null : () => score(mistake, true),
          child: const Text('Remembered'),
        ),
        OutlinedButton(
          onPressed: store.busy ? null : () => score(mistake, false),
          child: const Text('Try again later'),
        ),
      ],
    ]);
  }

  Future<void> score(Mistake mistake, bool remembered) async {
    final saved = await store.review(mistake, remembered);
    if (!mounted) return;
    if (saved) {
      setState(() => revealed = null);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(store.message ?? 'Another update is in progress.'),
        ),
      );
    }
  }

  Widget progress() {
    final bySubject = <String, List<Mistake>>{};
    for (final record in store.records) {
      bySubject.putIfAbsent(record.subject, () => []).add(record);
    }
    final subjects = bySubject.keys.toList()..sort();
    return page('Progress', [
      Text(
        '${store.records.fold(0, (total, record) => total + record.reviews)} reviews completed on current records',
      ),
      const SizedBox(height: 16),
      if (subjects.isEmpty)
        const Text('Subject progress appears after you log a mistake.'),
      for (final subject in subjects)
        Card(
          child: ListTile(
            title: Text(subject),
            subtitle: Text('${bySubject[subject]!.length} mistakes'),
            trailing: Text(
              '${bySubject[subject]!.where((record) => record.reviews > 0).length} reviewed',
            ),
          ),
        ),
    ]);
  }
}

class ReviewMeter extends StatelessWidget {
  const ReviewMeter({super.key, required this.total, required this.due});
  final int total;
  final int due;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 54,
              child: CircularProgressIndicator(
                value: total == 0 ? 0 : (total - due) / total,
                semanticsLabel: 'Mistakes up to date',
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$due due for review',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text('$total mistakes in your library'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MistakeForm extends StatefulWidget {
  const MistakeForm({super.key, required this.store, this.record});
  final MistakeStore store;
  final Mistake? record;

  @override
  State<MistakeForm> createState() => _MistakeFormState();
}

class _MistakeFormState extends State<MistakeForm> {
  final form = GlobalKey<FormState>();
  late final subject = TextEditingController(text: widget.record?.subject);
  late final prompt = TextEditingController(text: widget.record?.prompt);
  late final correction = TextEditingController(
    text: widget.record?.correction,
  );

  @override
  void dispose() {
    subject.dispose();
    prompt.dispose();
    correction.dispose();
    super.dispose();
  }

  Widget field(
    String label,
    TextEditingController controller,
    int limit,
    int lines,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      maxLength: limit,
      maxLines: lines,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
      validator: (value) =>
          value == null || value.trim().isEmpty ? 'Enter a value.' : null,
    ),
  );

  Future<void> remove() async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this mistake?'),
        content: const Text('Its correction and review count will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true || widget.store.busy) return;
    finish(await widget.store.delete(widget.record!));
  }

  void finish(bool saved) {
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.store.message ?? 'Another update is in progress.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text(widget.record == null ? 'Log a mistake' : 'Edit mistake'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  field('Subject', subject, 80, 1),
                  field('Question or mistake', prompt, 500, 3),
                  field('Correction', correction, 2000, 5),
                  FilledButton(
                    onPressed: widget.store.busy
                        ? null
                        : () async {
                            if (!form.currentState!.validate()) return;
                            finish(
                              await widget.store.save(
                                widget.record,
                                prompt.text.trim(),
                                correction.text.trim(),
                                subject.text.trim(),
                              ),
                            );
                          },
                    child: const Text('Save mistake'),
                  ),
                  if (widget.record != null)
                    TextButton(
                      onPressed: widget.store.busy ? null : remove,
                      child: const Text('Delete mistake'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
