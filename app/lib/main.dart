import 'package:flutter/material.dart';
import 'package:project_echo/core/app_config.dart';
import 'package:project_echo/core/user_preferences.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/features/add_knowledge/add_knowledge_screen.dart';
import 'package:project_echo/features/ask_echo/ask_echo_screen.dart';
import 'package:project_echo/features/knowledge_library/knowledge_library_screen.dart';
import 'package:project_echo/features/overview/overview_screen.dart';
import 'package:project_echo/features/project_memory/project_memory_screen.dart';
import 'package:project_echo/features/settings/settings_screen.dart';
import 'package:project_echo/services/api_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try { await UserPreferences.load(); } catch (_) { /* Use defaults if device storage is unavailable. */ }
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
      builder: (context, child) => ValueListenableBuilder<double>(
        valueListenable: UserPreferences.textScale,
        builder: (context, factor, _) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(MediaQuery.textScalerOf(context).scale(factor))),
          child: child!,
        ),
      ),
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
  int _askSessionToken = 0;
  String? _docSearchQuery;
  String? _docProjectFilter;
  String? _askInitialQuestion;
  String? _askSourceType;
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

  void _openAskRecall(String? question, {bool resetChat = false, String? sourceType}) {
    setState(() {
      _askInitialQuestion = question;
      _askSourceType = sourceType;
      if (resetChat) {
        _askSessionToken++;
      }
      _selectedIndex = 2;
    });
  }

  void _openAddKnowledge({String? fileExtension}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            title: const Text('Add Knowledge'),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.border),
            ),
          ),
          body: SafeArea(
            child: AddKnowledgeScreen(
              initialUploadExtension: fileExtension,
              apiService: widget.apiService,
              onRecordSaved: _triggerRefresh,
            ),
          ),
        ),
      ),
    );
  }

  static const _destinations = [
    (label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home),
    (label: 'Library', icon: Icons.library_books_outlined, activeIcon: Icons.library_books),
    (label: 'Ask Recall', icon: Icons.chat_bubble_outline, activeIcon: Icons.chat_bubble),
    (label: 'Memory', icon: Icons.history_outlined, activeIcon: Icons.history),
    (label: 'Settings', icon: Icons.settings_outlined, activeIcon: Icons.settings),
  ];

  Widget _buildActiveScreen() {
    switch (_selectedIndex) {
      case 0:
        return OverviewScreen(
          key: ValueKey('overview-$_refreshToken'),
          apiService: widget.apiService,
          onOpenDocuments: _openDocuments,
          onOpenAskRecall: (q, {sourceType}) => _openAskRecall(q, sourceType: sourceType),
          onOpenAddKnowledge: _openAddKnowledge,
          onDataChanged: _triggerRefresh,
        );
      case 1:
        return KnowledgeLibraryScreen(
          key: ValueKey('docs-$_refreshToken'),
          apiService: widget.apiService,
          initialQuery: _docSearchQuery,
          initialProject: _docProjectFilter,
          onAddRecordTap: _openAddKnowledge,
        );
      case 2:
        return AskEchoScreen(
          key: ValueKey('ask-$_refreshToken-$_askSessionToken'),
          apiService: widget.apiService,
          initialQuestion: _askInitialQuestion,
          sourceType: _askSourceType,
        );
      case 3:
        return ProjectMemoryScreen(
          key: ValueKey('memory-$_refreshToken'),
          apiService: widget.apiService,
        );
      case 4:
      default:
        return SettingsScreen(
          apiService: widget.apiService,
          onSettingsChanged: _triggerRefresh,
          onOpenLibrary: () => _openDocuments(''),
          onOpenAddKnowledge: _openAddKnowledge,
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
                width: 28,
                height: 28,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Text('RECALL', style: TextStyle(letterSpacing: 1.2)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: _ProfileButton(
              health: _health,
              onRefresh: _checkBackend,
            ),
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
        color: AppColors.navBackground,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 28,
                      height: 28,
                      fit: BoxFit.cover,
                      semanticLabel: 'Recall - AI Organizational Memory',
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'RECALL',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: AppColors.mainText,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
              child: ElevatedButton.icon(
                onPressed: () => _openAskRecall(null, resetChat: true),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New conversation'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlack,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: _destinations.length,
                itemBuilder: (context, idx) {
                  final d = _destinations[idx];
                  final selected = _selectedIndex == idx;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Material(
                      color: selected ? AppColors.border : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(() => _selectedIndex = idx),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          child: Row(
                            children: [
                              Icon(
                                selected ? d.activeIcon : d.icon,
                                size: 19,
                                color: selected
                                    ? AppColors.primaryBlack
                                    : AppColors.secondaryText,
                              ),
                              const SizedBox(width: 11),
                              Text(
                                d.label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected
                                      ? AppColors.primaryBlack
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
              child: _ProfileButton(
                health: _health,
                onRefresh: _checkBackend,
                expanded: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileButton extends StatelessWidget {
  final HealthStatus? health;
  final VoidCallback onRefresh;
  final bool expanded;

  const _ProfileButton({
    required this.health,
    required this.onRefresh,
    this.expanded = false,
  });

  void _showProfileDialog(BuildContext context) {
    final online = health?.healthy ?? false;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.surfaceWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 20,
                      backgroundColor: AppColors.primaryBlack,
                      child: Icon(Icons.person_outline,
                          color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Workspace Profile',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.mainText,
                            ),
                          ),
                          Text(
                            UserPreferences.displayName,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppColors.border),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: online
                            ? AppColors.primaryBlack
                            : AppColors.secondaryText,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        online ? 'Backend Connected' : 'Backend Offline',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.mainText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Records: ${health?.recordsCount ?? 0}  •  Mode: ${(health?.aiConfigured ?? false) ? 'AI (${health!.aiProvider})' : 'Search-only'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        onRefresh();
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Refresh'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (expanded) {
      return InkWell(
        onTap: () => _showProfileDialog(context),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primaryBlack,
                child: Icon(Icons.person_outline,
                    color: Colors.white, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workspace Profile',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.mainText,
                      ),
                    ),
                    Text(
                      UserPreferences.displayName,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.more_horiz,
                  size: 18, color: AppColors.secondaryText),
            ],
          ),
        ),
      );
    }

    return InkWell(
      onTap: () => _showProfileDialog(context),
      borderRadius: BorderRadius.circular(20),
      child: const CircleAvatar(
        radius: 17,
        backgroundColor: AppColors.primaryBlack,
        child: Icon(Icons.person_outline, color: Colors.white, size: 18),
      ),
    );
  }
}
