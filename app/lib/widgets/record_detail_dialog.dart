import 'package:flutter/material.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/services/api_service.dart';

Future<void> showOriginalRecordDialog(
  BuildContext context, {
  required ApiService apiService,
  String? recordId,
  KnowledgeRecord? initialRecord,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => _RecordDetailDialog(
      apiService: apiService,
      recordId: recordId ?? initialRecord?.id ?? '',
      initialRecord: initialRecord,
    ),
  );
}

class _RecordDetailDialog extends StatefulWidget {
  final ApiService apiService;
  final String recordId;
  final KnowledgeRecord? initialRecord;

  const _RecordDetailDialog({
    required this.apiService,
    required this.recordId,
    this.initialRecord,
  });

  @override
  State<_RecordDetailDialog> createState() => _RecordDetailDialogState();
}

class _RecordDetailDialogState extends State<_RecordDetailDialog> {
  KnowledgeRecord? _record;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _record = widget.initialRecord;
    if (_record == null && widget.recordId.isNotEmpty) {
      _fetchRecord();
    }
  }

  Future<void> _fetchRecord() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fetched = await widget.apiService.getRecord(widget.recordId);
      if (!mounted) return;
      setState(() {
        _record = fetched;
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

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final dialogWidth = screenWidth > 640 ? 560.0 : screenWidth * 0.9;
    final srcType = _record?.sourceType ?? 'SOURCE';

    return Dialog(
      backgroundColor: AppColors.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: sourceTypeBgColor(srcType),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      srcType.toUpperCase(),
                      style: TextStyle(
                        color: sourceTypeColor(srcType),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _record?.title ?? 'Original Source',
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_record != null)
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    Text(
                      'Project: ${_record!.project ?? 'Uncategorized'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      'Date: ${_record!.dateRecorded ?? _record!.dateAdded}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              const Divider(height: 20, color: AppColors.border),
              Flexible(
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _error != null
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                style: const TextStyle(
                                    color: AppColors.errorText),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: _fetchRecord,
                                child: const Text('Retry'),
                              ),
                            ],
                          )
                        : SingleChildScrollView(
                            child: SelectableText(
                              _record?.content ?? 'No content available.',
                              style: const TextStyle(
                                color: AppColors.mainText,
                                fontSize: 14,
                                height: 1.6,
                              ),
                            ),
                          ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
