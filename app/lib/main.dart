import 'package:project_echo/services/api_service.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:flutter/material.dart';
import 'package:project_echo/core/app_config.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/features/add_knowledge/add_knowledge_screen.dart';
import 'package:project_echo/features/ask_echo/ask_echo_screen.dart';
import 'package:project_echo/features/knowledge_library/knowledge_library_screen.dart';
import 'package:project_echo/features/overview/overview_screen.dart';
import 'package:project_echo/features/project_memory/project_memory_screen.dart';
import 'package:project_echo/services/api_service.dart';

void main() {
  AppConfig.configure(baseUrl: AppConfig.baseUrl);
  runApp(const RecallApp());
}

class RecallApp extends StatelessWidget {
  final ApiService? apiService;

  const RecallApp({super.key, this.apiService});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF3156B8);
    const line = Color(0xFFE2E8F0);
    return MaterialApp(
      title: 'Recall — AI Organizational Memory',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      home: RecallShell(apiService: apiService ?? ApiService()),
    );
  }
}

class RecallShell extends StatefulWidget {
  final ApiService apiService;

  const RecallShell({super.key, required this.apiService});

  @override
  State<RecallShell> createState() => _RecallShellState();
}

class _RecallShellState extends State<RecallShell> {
  int _selectedIndex = 0;
  int _refreshToken = 0;
  String? _docSearchQuery;
  String? _docProjectFilter;
  String? _askInitialQuestion;
  HealthStatus? _health;

  @override
  void initState() {
    super.initState();
    _checkBackend();
  }

  Future<void> _checkBackend() async {
    final status = await widget.apiService.checkHealthStatus();
    if (!mounted) return;
    setState(() => _health = status);
  }

  void _triggerRefresh() {
    setState(() => _refreshToken++);
    _checkBackend();
  }

  void _openDocuments(String query, {String? project}) {
    setState(() {
      _docSearchQuery = query;
      _docProjectFilter = project;
      _selectedIndex = 1;
    });
  }

  void _openAskRecall(String? question) {
    setState(() {
      _askInitialQuestion = question;
      _selectedIndex = 2;
    });
  }

  static const _destinations = [
    (label: 'Overview', icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard),
    (label: 'Documents', icon: Icons.folder_copy_outlined, activeIcon: Icons.folder_copy),
    (label: 'Ask Recall', icon: Icons.chat_bubble_outline, activeIcon: Icons.chat_bubble),
    (label: 'Memory', icon: Icons.timeline_outlined, activeIcon: Icons.timeline),
    (label: 'Add', icon: Icons.add_circle_outline, activeIcon: Icons.add_circle),
  ];

  Widget _buildActiveScreen() {
    switch (_selectedIndex) {
      case 0:
        return OverviewScreen(
          key: ValueKey('overview-$_refreshToken'),
          apiService: widget.apiService,
          onOpenDocuments: _openDocuments,
          onOpenAskRecall: _openAskRecall,
          onOpenAddKnowledge: () => setState(() => _selectedIndex = 4),
          onDataChanged: _triggerRefresh,
        );
      case 1:
        return KnowledgeLibraryScreen(
          key: ValueKey('docs-$_refreshToken'),
          apiService: widget.apiService,
          initialQuery: _docSearchQuery,
          initialProject: _docProjectFilter,
          onAddRecordTap: () => setState(() => _selectedIndex = 4),
        );
      case 2:
        return AskEchoScreen(
          key: ValueKey('ask-$_refreshToken'),
          apiService: widget.apiService,
          initialQuestion: _askInitialQuestion,
        );
      case 3:
        return ProjectMemoryScreen(
          key: ValueKey('memory-$_refreshToken'),
          apiService: widget.apiService,
        );
      case 4:
      default:
        return AddKnowledgeScreen(
          apiService: widget.apiService,
          onRecordSaved: _triggerRefresh,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 840;

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            _buildDesktopSidebar(),
            Expanded(
              child: SafeArea(
                child: _buildActiveScreen(),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/app_icon.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Text('Recall'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _ConnectionBadge(health: _health, onTap: _checkBackend),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: SafeArea(child: _buildActiveScreen()),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
          destinations: _destinations
              .map((d) => NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.activeIcon),
                    label: d.label,
                  ))
              .toList(),
        ),
      ),
    );
  }

  Widget _buildDesktopSidebar() {
    return Container(
      width: 244,
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/images/logo.png',
                  height: 68,
                  fit: BoxFit.contain,
                  semanticLabel: 'Recall - AI Organizational Memory',
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: _destinations.length,
                itemBuilder: (context, idx) {
                  final d = _destinations[idx];
                  final selected = _selectedIndex == idx;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Material(
                      color: selected ? AppColors.paleBlue : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _selectedIndex = idx),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                          child: Row(
                            children: [
                              Icon(
                                selected ? d.activeIcon : d.icon,
                                size: 20,
                                color: selected
                                    ? AppColors.primaryBlue
                                    : AppColors.secondaryText,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                d.label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected
                                      ? AppColors.primaryBlue
                                      : AppColors.mainText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.all(14),
              child: _ConnectionBadge(health: _health, onTap: _checkBackend),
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

class _ConnectionBadge extends StatelessWidget {
  final HealthStatus? health;
  final VoidCallback onTap;

  const _ConnectionBadge({required this.health, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final online = health?.healthy ?? false;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: online ? AppColors.paleBlue : const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: online ? AppColors.border : const Color(0xFFFECACA),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: online ? AppColors.successGreen : AppColors.errorRed,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              online ? 'Connected' : 'Offline',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: online ? AppColors.primaryBlue : AppColors.errorRed,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
