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
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined,
                        size: 48, color: AppColors.errorRed),
                    const SizedBox(height: 12),
                    Text('Backend Unavailable',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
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
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadOverview,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderBanner(context),
                  const SizedBox(height: 20),
                  _buildSearchBar(context),
                  const SizedBox(height: 24),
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

  Widget _buildHeaderBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.paleBlue,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 520;
          final textBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Organizational Memory Workspace',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Preserve project decisions, search across documents, and ask Recall with source citations.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppColors.secondaryText),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _StatusChip(
                    icon: Icons.description_outlined,
                    label: '${_records.length} Records',
                  ),
                  _StatusChip(
                    icon: Icons.folder_outlined,
                    label: '${_projects.length} Collections',
                  ),
                  _StatusChip(
                    icon: _health.aiConfigured
                        ? Icons.auto_awesome
                        : Icons.search,
                    label: _health.aiConfigured
                        ? 'AI: ${_health.aiProvider}'
                        : 'Search-only fallback',
                  ),
                ],
              ),
            ],
          );

          final actions = Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: widget.onOpenAddKnowledge,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Knowledge'),
              ),
              OutlinedButton.icon(
                onPressed: () => widget.onOpenAskRecall(null),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Ask Recall'),
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                textBlock,
                const SizedBox(height: 14),
                actions,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: textBlock),
              const SizedBox(width: 16),
              actions,
            ],
          );
        },
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 520;
            final field = TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText:
                    'Search records or ask a question (e.g. "Why was ETL chosen?")',
                prefixIcon: Icon(Icons.search, color: AppColors.secondaryText),
              ),
              onSubmitted: (value) {
                final q = value.trim();
                if (q.isNotEmpty) {
                  widget.onOpenDocuments(q);
                }
              },
            );

            final buttons = Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () =>
                      widget.onOpenDocuments(_searchController.text.trim()),
                  child: const Text('Search Docs'),
                ),
                ElevatedButton(
                  onPressed: () =>
                      widget.onOpenAskRecall(_searchController.text.trim()),
                  child: const Text('Ask Recall'),
                ),
              ],
            );

            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  field,
                  const SizedBox(height: 10),
                  buttons,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: field),
                const SizedBox(width: 10),
                buttons,
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyWorkspace(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: AppColors.paleBlue,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.library_books_outlined,
                size: 36,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Your workspace is empty',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Add project notes or upload TXT/PDF documents to start building organizational memory, or import the sample dataset for a quick demo.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.secondaryText),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 12,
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
      ),
    );
  }

  Widget _buildCollectionsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Collections', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: _projects.map((proj) {
            return SizedBox(
              width: 220,
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => widget.onOpenDocuments('', project: proj.name),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.paleBlue,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.folder_outlined,
                            color: AppColors.primaryBlue,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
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
                      ],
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
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            TextButton(
              onPressed: () => widget.onOpenDocuments(''),
              child: const Text('View all'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...recent.map((record) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => showOriginalRecordDialog(
                  context,
                  apiService: widget.apiService,
                  initialRecord: record,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.paleBlue,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              record.sourceType.toUpperCase(),
                              style: const TextStyle(
                                color: AppColors.primaryBlue,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              record.title,
                              style: Theme.of(context).textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            record.dateRecorded ?? record.dateAdded.split(' ').first,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        record.content,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontSize: 13),
                      ),
                    ],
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

class _StatusChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _StatusChip({required this.icon, required this.label});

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
          Icon(icon, size: 14, color: AppColors.primaryBlue),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.mainText,
            ),
          ),
        ],
      ),
    );
  }
}
