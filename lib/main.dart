import 'package:flutter/material.dart';

void main() => runApp(const RecallApp());

const canvas = Color(0xFFF5F5F3);
const paper = Color(0xFFFFFFFF);
const action = Color(0xFF242424);
const border = Color(0xFFE5E5E0);
const ink = Color(0xFF171717);
const muted = Color(0xFF737373);

class RecallApp extends StatelessWidget {
  const RecallApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Recall',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: canvas,
          colorScheme: ColorScheme.fromSeed(seedColor: action, surface: paper),
          fontFamily: 'Inter',
          textTheme: const TextTheme(
            headlineMedium: TextStyle(color: ink, fontWeight: FontWeight.w700, letterSpacing: -.7),
            titleLarge: TextStyle(color: ink, fontWeight: FontWeight.w700, letterSpacing: -.35),
            titleMedium: TextStyle(color: ink, fontWeight: FontWeight.w600),
            bodyMedium: TextStyle(color: ink, height: 1.45),
            bodySmall: TextStyle(color: muted),
          ),
        ),
        home: const RecallShell(),
      );
}

class Memory {
  const Memory(this.title, this.type, this.preview, this.date, this.icon);
  final String title, type, preview, date;
  final IconData icon;
}

const memories = [
  Memory('Team stand-up', 'Meeting note', 'Save a note, find it with search, then open the source.', 'Today · 4:20 PM', Icons.description_outlined),
  Memory('Build the demo in Flutter', 'Decision', 'One Flutter build lets us show Recall on Android and web.', 'Dec 4', Icons.verified_outlined),
  Memory('Demo checklist', 'File', 'Show the original meeting note beside each result.', 'Dec 3', Icons.menu_book_outlined),
  Memory('How we check our sources', 'Research', 'Keep the original context one tap away.', 'Dec 2', Icons.book_outlined),
];

class RecallShell extends StatefulWidget {
  const RecallShell({super.key});
  @override
  State<RecallShell> createState() => _RecallShellState();
}

class _RecallShellState extends State<RecallShell> {
  int page = 0;
  final search = TextEditingController();
  final note = TextEditingController();
  String query = '';

  @override
  void dispose() {
    search.dispose();
    note.dispose();
    super.dispose();
  }

  void openCapture() {
    note.clear();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: paper,
        title: const Text('New memory'),
        content: SizedBox(
          width: 440,
          child: TextField(
            controller: note,
            autofocus: true,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Write a note or paste a link…',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: action, foregroundColor: paper),
            onPressed: () {
              if (note.text.trim().isNotEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Memory saved')));
              }
              Navigator.pop(context);
            },
            child: const Text('Save memory'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final desktop = box.maxWidth >= 760;
      final selected = page == 1 || query.isNotEmpty;
      final content = _content(desktop, selected);
      if (!desktop) {
        return Scaffold(
          appBar: AppBar(
            backgroundColor: canvas,
            title: const Text('recall.', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -1.2)),
            actions: [IconButton(onPressed: openCapture, icon: const Icon(Icons.add))],
          ),
          body: content,
          bottomNavigationBar: NavigationBar(
            backgroundColor: paper,
            selectedIndex: page,
            onDestinationSelected: (value) => setState(() { page = value; query = ''; search.clear(); }),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.library_books_outlined), label: 'Library'),
              NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
            ],
          ),
        );
      }
      return Scaffold(
        body: Row(children: [
          Container(
            width: 236,
            decoration: const BoxDecoration(color: paper, border: Border(right: BorderSide(color: border))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.fromLTRB(25, 28, 20, 38), child: Text('recall.', style: TextStyle(color: ink, fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -1.2))),
              _navItem(Icons.home_outlined, 'Home', 0),
              _navItem(Icons.library_books_outlined, 'Library', 1),
              _navItem(Icons.person_outline, 'Profile', 2),
              const Spacer(),
              const Padding(padding: EdgeInsets.all(22), child: Text('Vishnu S', style: TextStyle(color: muted, fontSize: 13))),
            ]),
          ),
          Expanded(child: content),
        ]),
      );
    });
  }

  Widget _navItem(IconData icon, String label, int index) {
    final active = page == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        selected: active,
        selectedTileColor: canvas,
        leading: Icon(icon, color: active ? action : muted, size: 20),
        title: Text(label, style: TextStyle(color: active ? ink : muted, fontSize: 14, fontWeight: active ? FontWeight.w600 : FontWeight.w400)),
        onTap: () => setState(() { page = index; query = ''; search.clear(); }),
      ),
    );
  }

  Widget _content(bool desktop, bool library) {
    final filtered = memories.where((m) => ('${m.title} ${m.type} ${m.preview}').toLowerCase().contains(query.toLowerCase())).toList();
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: EdgeInsets.fromLTRB(desktop ? 44 : 20, desktop ? 38 : 20, desktop ? 44 : 20, 32),
          children: [
            Row(children: [
              Expanded(child: Text(library ? 'Library' : page == 2 ? 'Profile' : 'Your workspace', style: Theme.of(context).textTheme.headlineMedium)),
              if (desktop)
                FilledButton.icon(
                  onPressed: openCapture,
                  style: FilledButton.styleFrom(backgroundColor: action, foregroundColor: paper, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New memory'),
                ),
            ]),
            const SizedBox(height: 24),
            TextField(
              controller: search,
              onChanged: (value) => setState(() { query = value; page = 1; }),
              decoration: InputDecoration(
                hintText: library ? 'Search library' : 'Search memories',
                prefixIcon: const Icon(Icons.search, color: muted),
                filled: true,
                fillColor: paper,
                contentPadding: const EdgeInsets.symmetric(vertical: 17),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: border)),
              ),
            ),
            const SizedBox(height: 32),
            if (!library && query.isEmpty) ...[
              Text('Follow-up', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 14),
              _followUp(desktop),
              const SizedBox(height: 32),
            ],
            Row(children: [
              Expanded(child: Text(query.isNotEmpty ? 'Results' : library ? 'All memories' : 'Recent memories', style: Theme.of(context).textTheme.titleLarge)),
              if (library) Text('${filtered.length} memories', style: const TextStyle(color: muted, fontSize: 13)),
            ]),
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(vertical: 32), child: Text('No memories found.', style: TextStyle(color: muted)))
            else if (desktop && !library && query.isEmpty)
              _memoryGrid(filtered.take(3).toList())
            else
              ...filtered.map(_memoryRow),
          ],
        ),
      ),
    );
  }

  Widget _followUp(bool desktop) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: paper, border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Finish the demo walkthrough', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink)),
          const SizedBox(height: 8),
          const Text('Team stand-up · 4 of 6 tasks done', style: TextStyle(color: muted, fontSize: 13)),
          const SizedBox(height: 18),
          ClipRRect(borderRadius: BorderRadius.circular(5), child: const LinearProgressIndicator(value: .67, minHeight: 5, backgroundColor: canvas, color: action)),
        ]),
      );

  Widget _memoryGrid(List<Memory> items) => Wrap(
        spacing: 14,
        runSpacing: 14,
        children: items.map((m) => SizedBox(width: 300, child: _memoryCard(m))).toList(),
      );

  Widget _memoryCard(Memory m) => InkWell(
        onTap: () => _showMemory(m),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: paper, border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(m.icon, color: action, size: 20),
            const SizedBox(height: 18),
            Text(m.type, style: const TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 5),
            Text(m.title, style: const TextStyle(color: ink, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(m.date, style: const TextStyle(color: muted, fontSize: 12)),
          ]),
        ),
      );

  Widget _memoryRow(Memory m) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: () => _showMemory(m),
          borderRadius: BorderRadius.circular(11),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: paper, border: Border.all(color: border), borderRadius: BorderRadius.circular(11)),
            child: Row(children: [
              Container(width: 42, height: 42, decoration: BoxDecoration(color: canvas, borderRadius: BorderRadius.circular(10)), child: Icon(m.icon, color: action, size: 20)),
              const SizedBox(width: 13),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 4),
                Text('${m.type} · ${m.date}', style: const TextStyle(color: muted, fontSize: 12)),
              ])),
              if (MediaQuery.sizeOf(context).width > 500) const Icon(Icons.chevron_right, color: muted),
            ]),
          ),
        ),
      );

  void _showMemory(Memory memory) {
    showDialog<void>(context: context, builder: (context) => AlertDialog(
      backgroundColor: paper,
      title: Text(memory.title),
      content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(memory.preview, style: const TextStyle(color: ink, height: 1.5)),
        const SizedBox(height: 20),
        const Divider(color: border),
        const Text('Source', style: TextStyle(color: muted, fontSize: 12)),
        const SizedBox(height: 6),
        Text('${memory.type} · ${memory.date}', style: const TextStyle(color: ink, fontSize: 13)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    ));
  }
}
