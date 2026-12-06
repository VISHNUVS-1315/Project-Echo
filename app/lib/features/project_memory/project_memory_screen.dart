import 'package:flutter/material.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/features/project_memory/timeline_model.dart';
import 'package:project_echo/services/api_service.dart';
import 'package:project_echo/widgets/record_detail_dialog.dart';

class ProjectMemoryScreen extends StatefulWidget {
  final int refreshToken;
  final ApiService apiService;

  const ProjectMemoryScreen({
    super.key,
    this.refreshToken = 0,
    required this.apiService,
  });

  @override
  State<ProjectMemoryScreen> createState() => _ProjectMemoryScreenState();
}

class _ProjectMemoryScreenState extends State<ProjectMemoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<TimelineEntry> _timeline = [];
  List<String> _projects = ['All Projects'];
  String _selectedProject = 'All Projects';
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadTimeline();
  }

  @override
  void didUpdateWidget(covariant ProjectMemoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      _loadTimeline();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTimeline() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.apiService.listProjects(),
        widget.apiService.listTimeline(
          project: _selectedProject == 'All Projects' ? null : _selectedProject,
        ),
      ]);
      if (!mounted) return;
      final projSummaries = results[0] as List<ProjectSummary>;
      setState(() {
        _projects = [
          'All Projects',
          ...projSummaries.map((p) => p.name),
        ];
        if (!_projects.contains(_selectedProject)) {
          _selectedProject = 'All Projects';
        }
        _timeline = results[1] as List<TimelineEntry>;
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

  Future<void> _showAddTimelineDialog() async {
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    final projectController = TextEditingController(
      text: _selectedProject == 'All Projects' ? '' : _selectedProject,
    );
    String selectedType = 'decision';
    String selectedDate = DateTime.now().toIso8601String().split('T').first;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              backgroundColor: AppColors.surfaceWhite,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.border),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Add Memory Entry',
                          style: Theme.of(ctx).textTheme.titleLarge),
                      const SizedBox(height: 14),
                      TextField(
                        controller: titleController,
                        decoration: const InputDecoration(labelText: 'Title'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedType,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(
                              value: 'decision', child: Text('Decision')),
                          DropdownMenuItem(
                              value: 'meeting', child: Text('Meeting')),
                          DropdownMenuItem(
                              value: 'update', child: Text('Update')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() => selectedType = v);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: projectController,
                        decoration: const InputDecoration(
                            labelText: 'Project (optional)'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setDialogState(() {
                              selectedDate =
                                  '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                            });
                          }
                        },
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text('Date: $selectedDate'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: contentController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Summary / Notes',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: saving
                                ? null
                                : () => Navigator.of(dialogCtx).pop(),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: saving
                                ? null
                                : () async {
                                    if (titleController.text.trim().isEmpty) {
                                      return;
                                    }
                                    setDialogState(() => saving = true);
                                    try {
                                      await widget.apiService.addTimelineEntry(
                                        TimelineEntry(
                                          id: '',
                                          recordId: '',
                                          title: titleController.text.trim(),
                                          date: selectedDate,
                                          type: selectedType,
                                          content: contentController.text
                                                  .trim()
                                                  .isNotEmpty
                                              ? contentController.text.trim()
                                              : null,
                                          project: projectController.text
                                                  .trim()
                                                  .isNotEmpty
                                              ? projectController.text.trim()
                                              : null,
                                        ),
                                      );
                                      if (dialogCtx.mounted) {
                                        Navigator.of(dialogCtx).pop();
                                      }
                                      await _loadTimeline();
                                    } catch (e) {
                                      setDialogState(() => saving = false);
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(content: Text('Error: $e')),
                                        );
                                      }
                                    }
                                  },
                            child: saving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Save'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
    contentController.dispose();
    projectController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _timeline.where((entry) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return entry.title.toLowerCase().contains(q) ||
          (entry.content ?? '').toLowerCase().contains(q) ||
          (entry.project ?? '').toLowerCase().contains(q);
    }).toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Project Memory',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        'Dated timeline of decisions, meetings, and updates.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: _showAddTimelineDialog,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Entry'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                decoration: AppDecorations.elevatedCard(radius: 14),
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 280,
                      child: TextField(
                        controller: _searchController,
                        decoration: const InputDecoration(
                          hintText: 'Filter timeline...',
                          prefixIcon: Icon(Icons.search,
                              color: AppColors.primaryBlack),
                        ),
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.trim()),
                      ),
                    ),
                    if (_projects.length > 1)
                      DropdownButtonHideUnderline(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 220),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(10),
                            color: AppColors.surfaceWhite,
                          ),
                          child: DropdownButton<String>(
                            value: _selectedProject,
                            isDense: true,
                            isExpanded: true,
                            items: _projects
                                .map((p) => DropdownMenuItem(
                                    value: p,
                                    child: Text(p,
                                        overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() => _selectedProject = value);
                              _loadTimeline();
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline,
                                    size: 48, color: AppColors.primaryBlack),
                                const SizedBox(height: 12),
                                Text(_error!, textAlign: TextAlign.center),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: _loadTimeline,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          )
                        : filtered.isEmpty
                            ? Center(
                                child: Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: AppDecorations.elevatedCard(),
                                  child: Text(
                                    'No dated memory entries yet.',
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: _loadTimeline,
                                child: ListView.separated(
                                  itemCount: filtered.length,
                                  separatorBuilder: (context, index) =>
                                      const SizedBox(height: 12),
                                  itemBuilder: (context, index) {
                                    final entry = filtered[index];
                                    final color = _typeColor(entry.type);
                                    final bg = _typeBgColor(entry.type);
                                    return IntrinsicHeight(
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          SizedBox(
                                            width: 24,
                                            child: Column(
                                              children: [
                                                Container(
                                                  width: 12,
                                                  height: 12,
                                                  margin: const EdgeInsets.only(
                                                      top: 18),
                                                  decoration: BoxDecoration(
                                                    color: color,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                        color: Colors.white,
                                                        width: 2),
                                                  ),
                                                ),
                                                if (index < filtered.length - 1)
                                                  Expanded(
                                                    child: Container(
                                                      width: 2,
                                                      color: AppColors.border,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Container(
                                              decoration:
                                                  AppDecorations.elevatedCard(
                                                      radius: 14),
                                              child: Material(
                                                color: Colors.transparent,
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  onTap: entry.recordId.isEmpty
                                                      ? null
                                                      : () =>
                                                          showOriginalRecordDialog(
                                                            context,
                                                            apiService: widget
                                                                .apiService,
                                                            recordId:
                                                                entry.recordId,
                                                          ),
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.all(
                                                            16),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Wrap(
                                                          spacing: 8,
                                                          runSpacing: 4,
                                                          crossAxisAlignment:
                                                              WrapCrossAlignment
                                                                  .center,
                                                          children: [
                                                            Container(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          8,
                                                                      vertical:
                                                                          3),
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: bg,
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            6),
                                                              ),
                                                              child: Text(
                                                                entry.type
                                                                    .toUpperCase(),
                                                                style:
                                                                    TextStyle(
                                                                  fontSize: 11,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: color,
                                                                ),
                                                              ),
                                                            ),
                                                            Text(
                                                              entry.date,
                                                              style: Theme.of(
                                                                      context)
                                                                  .textTheme
                                                                  .bodySmall,
                                                            ),
                                                            if (entry.project !=
                                                                null)
                                                              Text(
                                                                '• ${entry.project}',
                                                                style: Theme.of(
                                                                        context)
                                                                    .textTheme
                                                                    .bodySmall,
                                                              ),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                            height: 8),
                                                        Text(
                                                          entry.title,
                                                          style:
                                                              Theme.of(context)
                                                                  .textTheme
                                                                  .titleMedium,
                                                        ),
                                                        if (entry.content !=
                                                                null &&
                                                            entry.content!
                                                                .isNotEmpty) ...[
                                                          const SizedBox(
                                                              height: 5),
                                                          Text(
                                                            entry.content!,
                                                            maxLines: 3,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: Theme.of(
                                                                    context)
                                                                .textTheme
                                                                .bodySmall
                                                                ?.copyWith(
                                                                    fontSize:
                                                                        13,
                                                                    height:
                                                                        1.45),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _typeColor(String type) {
    switch (type.toLowerCase()) {
      case 'decision':
        return AppColors.primaryBlack;
      case 'meeting':
        return AppColors.charcoal;
      default:
        return AppColors.secondaryText;
    }
  }

  Color _typeBgColor(String type) {
    switch (type.toLowerCase()) {
      case 'decision':
        return AppColors.border;
      case 'meeting':
        return AppColors.softGrey;
      default:
        return AppColors.softGrey;
    }
  }
}
