import 'package:material_ui/material_ui.dart';

import 'data/mistake_store.dart';
import 'utils/app_theme.dart';
import 'views/dashboard_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LearnLoop());
}

class LearnLoop extends StatefulWidget {
  const LearnLoop({super.key});

  @override
  State<LearnLoop> createState() => _LearnLoopState();
}

class _LearnLoopState extends State<LearnLoop> {
  late Future<MistakeStore> storage = MistakeStore.open();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'LearnLoop',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: FutureBuilder<MistakeStore>(
      future: storage,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('LearnLoop could not open your local records.'),
                  TextButton(
                    onPressed: () =>
                        setState(() => storage = MistakeStore.open()),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }
        final store = snapshot.data;
        return store == null
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : DashboardScreen(store: store);
      },
    ),
  );
}
