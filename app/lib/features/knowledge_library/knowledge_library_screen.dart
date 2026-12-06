import 'package:flutter/material.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/services/api_service.dart';
import 'package:project_echo/widgets/record_detail_dialog.dart';

class KnowledgeLibraryScreen extends StatefulWidget {
  final int refreshToken;
  final ApiService apiService;
  final String? initialQuery;
  final String? initialProject;
  final VoidCallback? onAddRecordTap;

  const KnowledgeLibraryScreen({
    super.key,
    this.refreshToken = 0,
    required this.apiService,
    this.initialQuery,
    this.initialProject,
    this.onAddRecordTap,
  });

  @override
  State<KnowledgeLibraryScreen> createState() => _KnowledgeLibraryScreenState();
}

class _KnowledgeLibraryScreenState extends State<KnowledgeLibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<KnowledgeRecord> _records = [];
  List<String> _projects = [];
  bool _isLoading = true;
  String? _error;
  String _selectedProject = 'All Projects';
  String _selectedSourceType = 'All';
  bool _filtersExpanded = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
    }
    if (widget.initialProject != null && widget.initialProject!.isNotEmpty) {
      _selectedProject = widget.initialProject!;
    }
    _loadData();
  }

  @override
  void didUpdateWidget(covariant KnowledgeLibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken ||
        widget.initialQuery != oldWidget.initialQuery ||
        widget.initialProject != oldWidget.initialProject) {
      if (widget.initialQuery != null) {
        _searchController.text = widget.initialQuery!;
      }
      if (widget.initialProject != null && widget.initialProject!.isNotEmpty) {
        _selectedProject = widget.initialProject!;
      }
      _loadData();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.apiService.listProjects(),
        widget.apiService.listRecords(
          project: _selectedProject == 'All Projects' ? null : _selectedProject,
          query: _searchController.text.trim(),
          sourceType: _selectedSourceType == 'All'
              ? null
              : _selectedSourceType.toLowerCase(),
        ),
      ]);
      if (!mounted) return;
      final projectSummaries = results[0] as List<ProjectSummary>;
      setState(() {
        _projects = [
          'All Projects',
          ...projectSummaries.map((p) => p.name),
        ];
        if (!_projects.contains(_selectedProject)) {
          _selectedProject = 'All Projects';
        }
        _records = results[1] as List<KnowledgeRecord>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('All Documents',
                            style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        Text(
                          'Browse, filter, and inspect original preserved records.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (widget.onAddRecordTap != null)
                    ElevatedButton.icon(
                      onPressed: widget.onAddRecordTap,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add'),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _buildFilterBar(),
              const SizedBox(height: 16),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    final hasActiveFilter =
        _selectedProject != 'All Projects' || _selectedSourceType != 'All';
    return Container(
      decoration: AppDecorations.elevatedCard(radius: 14),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search documents...',
                    prefixIcon: const Icon(Icons.search,
                        color: AppColors.primaryBlack, size: 20),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              _loadData();
                            },
                            icon: const Icon(Icons.clear, size: 18),
                          )
                        : null,
                  ),
                  onSubmitted: (_) => _loadData(),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () =>
                    setState(() => _filtersExpanded = !_filtersExpanded),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _filtersExpanded || hasActiveFilter
                      ? AppColors.primaryBlack
                      : AppColors.softGrey,
                  foregroundColor: _filtersExpanded || hasActiveFilter
                      ? Colors.white
                      : AppColors.mainText,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                ),
                icon: Icon(
                  _filtersExpanded ? Icons.expand_less : Icons.tune,
                  size: 16,
                ),
                label: Text(hasActiveFilter ? 'Filter •' : 'Filter'),
              ),
            ],
          ),
          if (_filtersExpanded) ...[
            const Divider(height: 18, color: AppColors.border),
            if (_projects.length > 1) ...[
              Text(
                'Project',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              DropdownButtonHideUnderline(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(10),
                    color: AppColors.canvasBackground,
                  ),
                  child: DropdownButton<String>(
                    value: _selectedProject,
                    isDense: true,
                    isExpanded: true,
                    items: _projects
                        .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text(p, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _selectedProject = value);
                      _loadData();
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'File Type',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (hasActiveFilter)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _selectedProject = 'All Projects';
                        _selectedSourceType = 'All';
                      });
                      _loadData();
                    },
                    child: const Text('Reset'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...[
                  'All',
                  'Note',
                  'TXT',
                  'PDF',
                  'Document',
                  'Spreadsheet',
                  'Presentation',
                  'Image',
                  'Audio',
                  'Video',
                ].map((type) {
                  final selected = _selectedSourceType == type;
                  return ChoiceChip(
                    label: Text(type),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _selectedSourceType = type);
                      _loadData();
                    },
                  );
                }),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                size: 48, color: AppColors.primaryBlack),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _loadData,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_records.isEmpty) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: AppDecorations.elevatedCard(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.folder_open_outlined,
                  size: 48, color: AppColors.secondaryText),
              const SizedBox(height: 12),
              Text('No matching documents',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                'Try clearing filters or adding a new record.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        itemCount: _records.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final record = _records[index];
          return Container(
            decoration: AppDecorations.elevatedCard(radius: 14),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => showOriginalRecordDialog(
                  context,
                  apiService: widget.apiService,
                  recordId: record.id,
                  initialRecord: record,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: sourceTypeBgColor(record.sourceType),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              record.sourceType.toUpperCase(),
                              style: TextStyle(
                                color: sourceTypeColor(record.sourceType),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              record.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const Icon(Icons.open_in_new,
                              size: 16, color: AppColors.secondaryText),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        record.content,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppColors.secondaryText,
                              height: 1.45,
                            ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          _MetaTag(
                            icon: Icons.folder_outlined,
                            text: record.project ?? 'Uncategorized',
                          ),
                          _MetaTag(
                            icon: Icons.calendar_today_outlined,
                            text: record.dateRecorded ??
                                record.dateAdded.split(' ').first,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MetaTag extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MetaTag({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.canvasBackground,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.secondaryText),
          const SizedBox(width: 5),
          Text(text, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
