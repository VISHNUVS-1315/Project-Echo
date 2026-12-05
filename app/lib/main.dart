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
          ],
        ),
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
