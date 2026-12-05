import 'package:flutter/material.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/services/api_service.dart';
import 'package:project_echo/widgets/record_detail_dialog.dart';

class OverviewScreen extends StatefulWidget {
  final ApiService apiService;
  final void Function(String query, {String? project}) onOpenDocuments;
  final void Function(String? initialQuestion) onOpenAskRecall;
  final VoidCallback onOpenAddKnowledge;
  final VoidCallback onDataChanged;

  const OverviewScreen({
    super.key,
    required this.apiService,
    required this.onOpenDocuments,
    required this.onOpenAskRecall,
    required this.onOpenAddKnowledge,
    required this.onDataChanged,
  });

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;
  bool _importingDemo = false;
  String? _error;
  List<KnowledgeRecord> _records = [];
  List<ProjectSummary> _projects = [];
  HealthStatus _health = HealthStatus.offline();

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadOverview() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.apiService.checkHealthStatus(),
        widget.apiService.listRecords(),
        widget.apiService.listProjects(),
      ]);
      if (!mounted) return;
      setState(() {
        _health = results[0] as HealthStatus;
        _records = results[1] as List<KnowledgeRecord>;
        _projects = results[2] as List<ProjectSummary>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _importDemoData() async {
    setState(() => _importingDemo = true);
    try {
      final count = await widget.apiService.importDemoDataset();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(count > 0
              ? 'Imported $count sample Project Mercury & Atlas records.'
              : 'Sample dataset is already imported.'),
        ),
      );
      widget.onDataChanged();
      await _loadOverview();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to import sample dataset: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _importingDemo = false);
      }
    }
  }

  void _submitPrompt() {
    final text = _searchController.text.trim();
    widget.onOpenAskRecall(text.isEmpty ? null : text);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              decoration: AppDecorations.elevatedCard(),
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: const BoxDecoration(
                      color: AppColors.softGrey,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.cloud_off_outlined,
                        size: 36, color: AppColors.primaryBlack),
                  ),
                  const SizedBox(height: 14),
                  Text('Backend Unavailable',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: _loadOverview,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Retry Connection'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadOverview,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildCenteredHero(context),
                  const SizedBox(height: 22),
                  _buildComposerBox(context),
                  const SizedBox(height: 14),
                  _buildStarterChips(context),
                  const SizedBox(height: 32),
                  if (_records.isEmpty)
                    _buildEmptyWorkspace(context)
                  else ...[
                    _buildCollectionsSection(context),
                    const SizedBox(height: 24),
                    _buildRecentRecordsSection(context),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenteredHero(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: AppColors.softGrey,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.auto_awesome,
            size: 20,
            color: AppColors.primaryBlack,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'What would you like to know?',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.mainText,
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "Search across your team's documents, decisions, and conversations.",
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.secondaryText,
              ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            _MonochromePill(
              icon: Icons.description_outlined,
              label: '${_records.length} Records',
            ),
            _MonochromePill(
              icon: Icons.folder_outlined,
              label: '${_projects.length} Collections',
            ),
            _MonochromePill(
              icon: _health.aiConfigured ? Icons.auto_awesome : Icons.search,
              label: _health.aiConfigured
                  ? 'AI Active (${_health.aiProvider})'
                  : 'Search-only fallback',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildComposerBox(BuildContext context) {
    return Container(
      decoration: AppDecorations.elevatedCard(radius: 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchController,
            minLines: 2,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            decoration: const InputDecoration(
              hintText: 'Ask anything about your organization...',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
            onSubmitted: (_) => _submitPrompt(),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: widget.onOpenAddKnowledge,
                icon: const Icon(Icons.attach_file,
                    size: 16, color: AppColors.secondaryText),
                label: const Text(
                  'Attach files',
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () =>
                        widget.onOpenDocuments(_searchController.text.trim()),
                    child: const Text('Search Docs'),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: ElevatedButton(
                      onPressed: _submitPrompt,
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: AppColors.primaryBlack,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Icon(Icons.arrow_forward, size: 18),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStarterChips(BuildContext context) {
    final prompts = [
      'Why was the ETL pipeline adopted?',
      'What is the system latency?',
      'What are the Q2 goals?',
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: prompts.map((p) {
        return OutlinedButton(
          onPressed: () => widget.onOpenAskRecall(p),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  p,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.mainText,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward,
                  size: 13, color: AppColors.secondaryText),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildEmptyWorkspace(BuildContext context) {
    return Container(
      decoration: AppDecorations.elevatedCard(),
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: AppColors.softGrey,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_stories_outlined,
              size: 32,
              color: AppColors.primaryBlack,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Your workspace is empty',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Add project notes or upload TXT/PDF documents to start building organizational memory, or import the sample dataset.',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.secondaryText, height: 1.5),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: widget.onOpenAddKnowledge,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add First Record'),
              ),
              OutlinedButton.icon(
                onPressed: _importingDemo ? null : _importDemoData,
                icon: _importingDemo
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined, size: 18),
                label: const Text('Import Sample Dataset'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Collections', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _projects.map((proj) {
            return SizedBox(
              width: 220,
              child: Container(
                decoration: AppDecorations.elevatedCard(radius: 12),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => widget.onOpenDocuments('', project: proj.name),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.softGrey,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.folder_outlined,
                              color: AppColors.primaryBlack,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  proj.name,
                                  style: Theme.of(context).textTheme.titleMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${proj.recordCount} record${proj.recordCount == 1 ? '' : 's'}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right,
                              size: 18, color: AppColors.secondaryText),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildRecentRecordsSection(BuildContext context) {
    final recent = _records.take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text('Recent Records',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            TextButton(
              onPressed: () => widget.onOpenDocuments(''),
              child: const Text('View all >'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...recent.map((record) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              decoration: AppDecorations.elevatedCard(radius: 12),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => showOriginalRecordDialog(
                    context,
                    apiService: widget.apiService,
                    initialRecord: record,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.softGrey,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.history,
                            size: 18,
                            color: AppColors.primaryBlack,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.title,
                                style: Theme.of(context).textTheme.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${record.project ?? 'Uncategorized'} · ${record.sourceType.toUpperCase()} · ${record.dateRecorded ?? record.dateAdded.split(' ').first}',
                                style: Theme.of(context).textTheme.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right,
                            size: 18, color: AppColors.secondaryText),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _MonochromePill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MonochromePill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.primaryBlack),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.mainText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
