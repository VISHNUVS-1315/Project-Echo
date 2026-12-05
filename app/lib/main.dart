import 'package:flutter/material.dart';
import 'package:project_echo/features/knowledge_library/knowledge_library_screen.dart';
import 'package:project_echo/features/ask_echo/ask_echo_screen.dart';
import 'package:project_echo/features/project_memory/project_memory_screen.dart';

void main() => runApp(const ProjectEchoApp());

class ProjectEchoApp extends StatelessWidget {
  const ProjectEchoApp({super.key});
  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF292929);
    const line = Color(0xFFE5E5E5);
    return MaterialApp(
      title: 'Recall',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF6F6F5),
        colorScheme: const ColorScheme.light(
          primary: ink, onPrimary: Colors.white,
          secondary: Color(0xFF666666), onSecondary: Colors.white,
          surface: Colors.white, onSurface: Color(0xFF242424),
          outline: Color(0xFFDDDDDD), outlineVariant: line,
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
            borderSide: const BorderSide(color: Color(0xFFDDDDDD)),
          ),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white, indicatorColor: Color(0xFFEDEDED),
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
      final content = IndexedStack(index: selected, children: pages);
      return Scaffold(
        body: Row(children: [
          if (wide) Container(
            width: 240,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(right: BorderSide(color: Color(0xFFE5E5E5))),
            ),
            padding: const EdgeInsets.fromLTRB(16, 32, 16, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(
                padding: EdgeInsets.only(left: 12, bottom: 40),
                child: Text('↻  recall.', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
              ),
              for (var index = 0; index < labels.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    selected: selected == index,
                    selectedTileColor: const Color(0xFFEDEDED),
                    leading: Icon(icons[index]),
                    title: Text(labels[index]),
                    onTap: () => setState(() => selected = index),
                  ),
                ),
              const Spacer(),
              const Divider(),
              const ListTile(
                leading: CircleAvatar(backgroundColor: Color(0xFFE5E5E5), child: Text('R')),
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

class RecallOverview extends StatelessWidget {
  const RecallOverview({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('recall.')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Find what your team knows.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -1.2)),
            const SizedBox(height: 14),
            const Text('Shared knowledge, decisions and documents.',
              textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF777777))),
            const SizedBox(height: 30),
            Card(child: ListTile(
              contentPadding: const EdgeInsets.all(18),
              leading: const Icon(Icons.search),
              title: const Text('Ask about your workspace'),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () => Navigator.pushNamed(context, '/ask'),
            )),
            const SizedBox(height: 20),
            Card(child: ListTile(
              contentPadding: const EdgeInsets.all(18),
              leading: const Icon(Icons.description_outlined),
              title: const Text('Knowledge library'),
              subtitle: const Text('Add a source or open saved records'),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () => Navigator.pushNamed(context, '/knowledge'),
            )),
            const SizedBox(height: 12),
            Card(child: ListTile(
              contentPadding: const EdgeInsets.all(18),
              leading: const Icon(Icons.schedule),
              title: const Text('Project memory'),
              subtitle: const Text('Review decisions and project updates'),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () => Navigator.pushNamed(context, '/memory'),
            )),
          ]),
        )),
      ),
    );
  }
}
