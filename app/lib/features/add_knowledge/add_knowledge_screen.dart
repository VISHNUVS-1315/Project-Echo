import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:project_echo/core/file_formats.dart';
import 'package:flutter/material.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/services/api_service.dart';
import 'package:project_echo/widgets/record_detail_dialog.dart';

class AddKnowledgeScreen extends StatefulWidget {
  final ApiService apiService;
  final VoidCallback onRecordSaved;
  final String? initialUploadExtension;

  const AddKnowledgeScreen({
    super.key,
    required this.apiService,
    required this.onRecordSaved,
    this.initialUploadExtension,
  });

  @override
  State<AddKnowledgeScreen> createState() => _AddKnowledgeScreenState();
}

class _AddKnowledgeScreenState extends State<AddKnowledgeScreen> {
  final _titleController = TextEditingController();
  final _projectController = TextEditingController();
  final _contentController = TextEditingController();

  bool _isUploadMode = false;
  String _entryType = 'update';
  String _dateRecorded = DateTime.now().toIso8601String().split('T').first;
  String? _selectedFilename;
  Uint8List? _selectedFileBytes;
  bool _submitting = false;
  String? _uploadStatus;
  String? _error;
  KnowledgeRecord? _lastSaved;

  @override
  void initState() {
    super.initState();
    if (widget.initialUploadExtension != null) {
      _isUploadMode = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickFile();
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _projectController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: widget.initialUploadExtension == null || widget.initialUploadExtension == 'all'
            ? FileType.any : FileType.custom,
        allowedExtensions: widget.initialUploadExtension == null || widget.initialUploadExtension == 'all'
            ? null : FileFormats.forGroup(widget.initialUploadExtension),
        withData: true,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.size > 50 * 1024 * 1024) {
        setState(() => _error = 'Maximum file size is 50 MB.');
        return;
      }
      if (file.bytes == null) {
        setState(() => _error = 'Could not read selected file bytes.');
        return;
      }
      setState(() {
        _error = null;
        _selectedFilename = file.name;
        _selectedFileBytes = file.bytes;
        if (_titleController.text.trim().isEmpty) {
          _titleController.text = file.name
              .replaceAll(RegExp(r'\.[^.]+$'), '');
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'File picker error: $e');
    }
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Please enter a title.');
      return;
    }

    if (!_isUploadMode && _contentController.text.trim().isEmpty) {
      setState(() => _error = 'Please enter note content.');
      return;
    }
    if (_isUploadMode &&
        (_selectedFileBytes == null || _selectedFilename == null)) {
      setState(() => _error = 'Please select a supported file.');
      return;
    }

    setState(() {
      _submitting = true;
      _uploadStatus = _isUploadMode ? 'Uploading file...' : 'Saving note...';
      _error = null;
    });

    try {
      KnowledgeRecord saved;
      final project = _projectController.text.trim().isEmpty
          ? null
          : _projectController.text.trim();

      if (_isUploadMode) {
        final ext = _selectedFilename!.split('.').last.toLowerCase();
        final isSlowFile = const {
          'pdf', 'png', 'jpg', 'jpeg', 'webp', 'bmp', 'tif', 'tiff', 'gif',
          'mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac', 'mp4', 'mov', 'webm', 'avi',
        }.contains(ext);
        saved = await widget.apiService.uploadFile(
          title: title,
          bytes: _selectedFileBytes!,
          filename: _selectedFilename!,
          project: project,
          dateRecorded: _dateRecorded,
          entryType: _entryType,
          asyncProcess: isSlowFile,
        );
        if (saved.status == 'processing') {
          if (mounted) {
            setState(() => _uploadStatus = 'Processing file...');
          }
          for (var i = 0; i < 60; i++) {
            await Future<void>.delayed(const Duration(seconds: 2));
            saved = await widget.apiService.getRecord(saved.id);
            if (saved.status == 'ready' || saved.status == 'failed') break;
          }
          if (saved.status == 'failed') {
            throw Exception(saved.errorMessage ?? 'File processing failed.');
          }
          if (saved.status != 'ready') {
            throw Exception('File is still processing in background.');
          }
        }
      } else {
        saved = await widget.apiService.createRecord(
          title: title,
          content: _contentController.text.trim(),
          sourceType: 'note',
          project: project,
          dateRecorded: _dateRecorded,
          entryType: _entryType,
        );
      }

      if (!mounted) return;
      _titleController.clear();
      _contentController.clear();
      setState(() {
        _submitting = false;
        _uploadStatus = 'Ready';
        _selectedFilename = null;
        _selectedFileBytes = null;
        _lastSaved = saved;
      });
      widget.onRecordSaved();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Record saved to organizational memory.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _uploadStatus = 'Failed';
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Add Knowledge',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Upload documents, spreadsheets, presentations, images, audio or video. Maximum 50 MB; recordings up to 10 minutes.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: AppDecorations.elevatedCard(),
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            avatar: const Icon(Icons.edit_note, size: 18),
                            label: const Text('Write Note'),
                            selected: !_isUploadMode,
                            onSelected: (_) =>
                                setState(() => _isUploadMode = false),
                          ),
                          ChoiceChip(
                            avatar: const Icon(Icons.upload_file, size: 18),
                            label: const Text('Upload file'),
                            selected: _isUploadMode,
                            onSelected: (_) =>
                                setState(() => _isUploadMode = true),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: _titleController,
                        decoration: const InputDecoration(
                          labelText: 'Title',
                          hintText: 'e.g. Meeting Decision - Q1 Architecture',
                        ),
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final narrow = constraints.maxWidth < 500;
                          final projectField = TextField(
                            controller: _projectController,
                            decoration: const InputDecoration(
                              labelText: 'Project (optional)',
                              hintText: 'e.g. Project Mercury',
                            ),
                          );
                          final typeField = DropdownButtonFormField<String>(
                            initialValue: _entryType,
                            decoration:
                                const InputDecoration(labelText: 'Memory Type'),
                            items: const [
                              DropdownMenuItem(
                                  value: 'update', child: Text('Update')),
                              DropdownMenuItem(
                                  value: 'decision', child: Text('Decision')),
                              DropdownMenuItem(
                                  value: 'meeting', child: Text('Meeting')),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _entryType = v);
                              }
                            },
                          );
                          if (narrow) {
                            return Column(
                              children: [
                                projectField,
                                const SizedBox(height: 14),
                                typeField,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: projectField),
                              const SizedBox(width: 12),
                              Expanded(child: typeField),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setState(() {
                                _dateRecorded =
                                    '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                              });
                            }
                          },
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: Text('Date Recorded: $_dateRecorded'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (!_isUploadMode)
                        TextField(
                          controller: _contentController,
                          maxLines: 6,
                          decoration: const InputDecoration(
                            labelText: 'Content',
                            hintText:
                                'Paste meeting notes, technical decisions, or issue postmortem...',
                            alignLabelWithHint: true,
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: AppColors.softGrey,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.cloud_upload_outlined,
                                  size: 38, color: AppColors.primaryBlack),
                              const SizedBox(height: 10),
                              Text(
                                _selectedFilename ??
                                    'Choose a document, image, audio, video or text/code file',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _pickFile,
                                icon: const Icon(Icons.attach_file, size: 18),
                                label: const Text('Select File'),
                              ),
                            ],
                          ),
                        ),
                      if (_uploadStatus != null && _error == null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.softGrey,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Status: $_uploadStatus',
                            style: const TextStyle(
                                color: AppColors.mainText,
                                fontSize: 13,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.errorBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                                color: AppColors.mainText, fontSize: 13),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: _submitting ? null : _submit,
                        icon: _submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.save_outlined, size: 18),
                        label: Text(_isUploadMode
                            ? 'Upload & Preserve'
                            : 'Save Record'),
                      ),
                    ],
                  ),
                ),
                if (_lastSaved != null &&
                    _lastSaved!.forgottenKnowledge.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _buildForgottenKnowledgeCard(context, _lastSaved!),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForgottenKnowledgeCard(
      BuildContext context, KnowledgeRecord saved) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.softGrey,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lightbulb_outline,
                  color: AppColors.primaryBlack, size: 22),
              const SizedBox(width: 8),
              Text(
                'Forgotten Knowledge Discovered',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: AppColors.primaryBlack),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Relevant historical records found while preserving "${saved.title}":',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          ...saved.forgottenKnowledge.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  decoration: AppDecorations.elevatedCard(radius: 12),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        item.relevanceReason,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.mainText),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.snippet,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => showOriginalRecordDialog(
                          context,
                          apiService: widget.apiService,
                          recordId: item.recordId,
                        ),
                        child: const Text('View Original Source'),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}
