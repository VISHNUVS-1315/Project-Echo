import 'package:project_echo/services/api_service.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:flutter/material.dart';
import 'package:project_echo/features/knowledge_library/knowledge_library_screen.dart';
import 'package:project_echo/features/ask_echo/ask_echo_screen.dart';
import 'package:project_echo/features/project_memory/project_memory_screen.dart';

void main() => runApp(const ProjectEchoApp());

class ProjectEchoApp extends StatelessWidget {
  const ProjectEchoApp({super.key});
  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF3156B8);
    const line = Color(0xFFE2E8F0);
    return MaterialApp(
      title: 'Recall',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFFFFFF),
        colorScheme: const ColorScheme.light(
          primary: ink, onPrimary: Colors.white,
          secondary: Color(0xFF64748B), onSecondary: Colors.white,
          surface: Colors.white, onSurface: Color(0xFF192438),
          outline: Color(0xFFE2E8F0), outlineVariant: line,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white, foregroundColor: ink,
          surfaceTintColor: Colors.transparent, elevation: 0,
          shape: Border(bottom: BorderSide(color: line)),
        ),
        cardTheme: CardThemeData(
          color: Colors.white, elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: const BorderSide(color: line),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true, fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white, indicatorColor: Color(0xFFEAF0FC),
        ),
        dividerTheme: const DividerThemeData(color: line),
      ),
      home: const HomeScreen(),
      routes: {
        '/knowledge': (_) => const KnowledgeLibraryScreen(),
        '/ask': (_) => const AskEchoScreen(),
        '/memory': (_) => const ProjectMemoryScreen(),
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selected = 0;
  final pages = const [
    RecallOverview(),
    AskEchoScreen(),
    KnowledgeLibraryScreen(),
    ProjectMemoryScreen(),
  ];
  static const labels = ['Overview', 'Ask Recall', 'Knowledge library', 'Activity'];
  static const icons = [
    Icons.home_outlined, Icons.search, Icons.description_outlined, Icons.schedule,
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 850;
      final content = KeyedSubtree(key: ValueKey(selected), child: pages[selected]);
      return Scaffold(
        body: Row(children: [
          if (wide) Container(
            width: 244,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(right: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            padding: const EdgeInsets.fromLTRB(16, 32, 16, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(
                padding: EdgeInsets.only(left: 12, bottom: 40),
                child: Text('recall.', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
              ),
              for (var index = 0; index < labels.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Material(
                    color: Colors.transparent,
                    child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    selected: selected == index,
                    selectedTileColor: const Color(0xFFEAF0FC),
                    leading: Icon(icons[index]),
                    title: Text(labels[index]),
                    onTap: () => setState(() => selected = index),
                  )),
                ),
              const Spacer(),
              const Divider(),
              const ListTile(
                leading: CircleAvatar(backgroundColor: Color(0xFFE2E8F0), child: Text('R')),
                title: Text('Recall workspace'),
              ),
            ]),
          ),
          Expanded(child: content),
        ]),
        bottomNavigationBar: wide ? null : NavigationBar(
          selectedIndex: selected,
          onDestinationSelected: (value) => setState(() => selected = value),
          destinations: [
            for (var index = 0; index < labels.length; index++)
              NavigationDestination(
                icon: Icon(icons[index]),
                label: index == 2 ? 'Library' : labels[index],
              ),
          ],
        ),
      );
    });
  }
}


class RecallOverview extends StatefulWidget {
  const RecallOverview({super.key});
  @override
  State<RecallOverview> createState() => _RecallOverviewState();
}

class _RecallOverviewState extends State<RecallOverview> {
  late Future<List<KnowledgeRecord>> records;
  @override
  void initState() {
    super.initState();
    records = ApiService().listRecords();
  }

  Future<void> library() async {
    await Navigator.pushNamed(context, '/knowledge');
    if (mounted) setState(() => records = ApiService().listRecords());
  }

  Widget heading(String title, VoidCallback onTap) => Row(children: [
    Expanded(child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600))),
    TextButton(onPressed: onTap, child: const Text('View all')),
  ]);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 850;
    return Scaffold(
      appBar: AppBar(
        title: Text(wide ? 'Workspace / Overview' : 'recall.',
          style: TextStyle(fontSize: wide ? 14 : 28, color: const Color(0xFF3156B8), fontWeight: FontWeight.w600)),
        actions: [
          Padding(padding: const EdgeInsets.only(right: 16),
            child: FilledButton(onPressed: library, child: const Text('+ Add knowledge'))),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(wide ? 36 : 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Overview', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text('Your team knowledge, in one place.', style: TextStyle(color: Color(0xFF64748B))),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: const Color(0xFFEAF0FC), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(wide ? 'Find an answer, not just a file.' : 'Find an answer.',
                style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              const Text('Search documents or ask Recall.', style: TextStyle(color: Color(0xFF64748B))),
              const SizedBox(height: 18),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => Navigator.pushNamed(context, '/ask'),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                  child: Row(children: [
                    const Expanded(child: Text('Search your workspace', style: TextStyle(color: Color(0xFF64748B)))),
                    FilledButton(onPressed: () => Navigator.pushNamed(context, '/ask'), child: const Text('Go')),
                  ]),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          heading('Collections', library),
          Builder(builder: (context) {
            final count = wide ? 4 : 2;
            final availableWidth = MediaQuery.sizeOf(context).width - (wide ? 244 + 72 : 40);
            return Wrap(spacing: 12, runSpacing: 12, children: [
              for (final item in [
                ('PF', 'Project files', const Color(0xFFEAF0FC), const Color(0xFF3156B8)),
                ('MN', 'Meeting notes', const Color(0xFFE8F4EE), const Color(0xFF267456)),
                if (wide) ('DE', 'Decisions', const Color(0xFFFFF2DD), const Color(0xFF926415)),
                if (wide) ('EN', 'Engineering', const Color(0xFFEEEAFB), const Color(0xFF6D4AB0)),
              ])
                SizedBox(width: (availableWidth - 12 * (count - 1)) / count,
                  child: Card(margin: EdgeInsets.zero, child: InkWell(
                    onTap: library,
                    borderRadius: BorderRadius.circular(11),
                    child: Padding(padding: const EdgeInsets.all(12), child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(width: 34, height: 34, alignment: Alignment.center,
                          decoration: BoxDecoration(color: item.$3, borderRadius: BorderRadius.circular(8)),
                          child: Text(item.$1, style: TextStyle(fontSize: 11, color: item.$4, fontWeight: FontWeight.w600))),
                        const SizedBox(height: 9),
                        Text(item.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ])),
                  )),
                ),
            ]);
          }),
          const SizedBox(height: 20),
          heading('Recently updated', library),
          FutureBuilder<List<KnowledgeRecord>>(
            future: records,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
              if (snapshot.hasError) return Card(child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(children: [
                  const Text('Connect to your backend to load documents.'),
                  TextButton(onPressed: () => setState(() => records = ApiService().listRecords()), child: const Text('Retry')),
                ]),
              ));
              final items = snapshot.data ?? [];
              if (items.isEmpty) return const Padding(
                padding: EdgeInsets.all(24), child: Text('No documents yet. Add knowledge to get started.'));
              return Column(children: [
                for (final record in items.take(4))
                  Column(children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(width: 40, height: 40, alignment: Alignment.center,
                        decoration: BoxDecoration(color: const Color(0xFFEAF0FC), borderRadius: BorderRadius.circular(9)),
                        child: Text(record.sourceType.toUpperCase(), style: const TextStyle(fontSize: 10, color: Color(0xFF3156B8)))),
                      title: Text(record.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      subtitle: Text(record.project ?? record.dateAdded, style: const TextStyle(fontSize: 12)),
                      onTap: () => showDialog<void>(context: context, builder: (context) => AlertDialog(
                        title: Text(record.title), content: SingleChildScrollView(child: SelectableText(record.content)),
                        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
                      )),
                    ),
                    const Divider(height: 1),
                  ]),
              ]);
            },
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: library, child: const Padding(
            padding: EdgeInsets.all(12), child: Text('+ Add knowledge'))),
        ]),
      ),
    );
  }
}
