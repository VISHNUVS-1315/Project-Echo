import 'package:flutter/material.dart';
import 'package:project_echo/core/app_config.dart';
import 'package:project_echo/core/product_copy.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/features/ask_echo/question_model.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/services/api_service.dart';
import 'package:project_echo/widgets/record_detail_dialog.dart';

class _QaTurn {
  final String question;
  final AnswerResponse response;

  _QaTurn({required this.question, required this.response});
}

class AskEchoScreen extends StatefulWidget {
  final int refreshToken;
  final bool isVisible;
  final ApiService apiService;
  final String? initialQuestion;
  final String? sourceType;

  const AskEchoScreen({
    super.key,
    this.refreshToken = 0,
    this.isVisible = false,
    required this.apiService,
    this.initialQuestion,
    this.sourceType,
  });

  @override
  State<AskEchoScreen> createState() => _AskEchoScreenState();
}

class _AskEchoScreenState extends State<AskEchoScreen> {
  final TextEditingController _questionController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_QaTurn> _turns = [];
  List<String> _projects = ['All Projects'];
  String _selectedProject = 'All Projects';
  List<KnowledgeRecord> _projectRecords = [];
  final Set<String> _selectedRecordIds = {};
  String _selectedBrain = 'auto';
  String? _pendingQuestion;
  String? _lastFailedQuestion;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedBrain = AppConfig.defaultBrain;
    if (widget.initialQuestion != null && widget.initialQuestion!.isNotEmpty) {
      _questionController.text = widget.initialQuestion!;
    }
    _loadProjects();
    _loadProjectRecords();
  }

  @override
  void didUpdateWidget(covariant AskEchoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken ||
        (widget.isVisible && !oldWidget.isVisible)) {
      _loadProjects();
      _loadProjectRecords();
    }
    if (widget.initialQuestion != oldWidget.initialQuestion &&
        widget.initialQuestion != null &&
        widget.initialQuestion!.isNotEmpty) {
      _questionController.text = widget.initialQuestion!;
    }
  }

  @override
  void dispose() {
    _questionController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadProjects() async {
    try {
      final summaries = await widget.apiService.listProjects();
      if (!mounted) return;
      final names = summaries
          .map((p) => p.name)
          .where((n) => n != 'Uncategorized')
          .toList();
      setState(() {
        _projects = ['All Projects', ...names];
        if (!_projects.contains(_selectedProject)) {
          _selectedProject = 'All Projects';
        }
      });
    } catch (_) {}
  }

  Future<void> _loadProjectRecords() async {
    try {
      final project =
          _selectedProject == 'All Projects' ? null : _selectedProject;
      final records = await widget.apiService.listRecords(project: project);
      if (!mounted) return;
      final validIds = records.map((r) => r.id).toSet();
      setState(() {
        _projectRecords = records;
        _selectedRecordIds.removeWhere((id) => !validIds.contains(id));
      });
    } catch (_) {}
  }

  String _diagnosticLabel(String code) {
    if (code.contains('missing_credentials')) {
      return 'AI key not configured on server — showing search excerpts.';
    }
    if (code.contains('authentication_failed')) {
      return 'AI provider authentication failed — showing search excerpts.';
    }
    if (code.contains('rate_limited')) {
      return 'AI provider rate limit reached — please retry shortly.';
    }
    if (code.contains('timeout')) {
      return 'AI provider timed out — please retry.';
    }
    if (code.contains('model_unavailable')) {
      return 'Configured AI model is unavailable — showing search excerpts.';
    }
    return 'AI provider temporarily unavailable — showing search excerpts.';
  }

  Future<void> _pickDocuments() async {
    final picked = Set<String>.from(_selectedRecordIds);
    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Scope to Documents'),
          content: SizedBox(
            width: 360,
            height: 300,
            child: _projectRecords.isEmpty
                ? const Center(child: Text('No documents in this project.'))
                : ListView.builder(
                    itemCount: _projectRecords.length,
                    itemBuilder: (_, i) {
                      final rec = _projectRecords[i];
                      final checked = picked.contains(rec.id);
                      return CheckboxListTile(
                        dense: true,
                        value: checked,
                        title: Text(rec.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                            rec.sourceType.toUpperCase(),
                            style: const TextStyle(fontSize: 11)),
                        onChanged: (v) {
                          setDialogState(() {
                            if (v == true) {
                              picked.add(rec.id);
                            } else {
                              picked.remove(rec.id);
                            }
                          });
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                setDialogState(() => picked.clear());
              },
              child: const Text('Clear'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        _selectedRecordIds
          ..clear()
          ..addAll(picked);
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _askQuestion([String? preset]) async {
    final question = (preset ?? _questionController.text).trim();
    if (question.isEmpty || _isLoading) return;

    final history = <ChatMessage>[];
    for (final turn in _turns) {
      history.add(ChatMessage(role: 'user', content: turn.question));
      history.add(ChatMessage(role: 'assistant', content: turn.response.answer));
    }

    _questionController.clear();
    setState(() {
      _isLoading = true;
      _pendingQuestion = question;
      _lastFailedQuestion = null;
      _error = null;
    });
    _scrollToBottom();

    try {
      final response = await widget.apiService.askQuestion(
        QuestionRequest(
          question: question,
          project: _selectedProject == 'All Projects' ? null : _selectedProject,
          history: history,
          aiProvider: _selectedBrain,
          sourceType: widget.sourceType,
          recordIds: _selectedRecordIds.isEmpty
              ? null
              : _selectedRecordIds.toList(),
        ),
      );
      if (!mounted) return;
      setState(() {
        _turns.add(_QaTurn(question: question, response: response));
        _pendingQuestion = null;
        _isLoading = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      if (_questionController.text.isEmpty) {
        _questionController.text = question;
      }
      setState(() {
        _pendingQuestion = null;
        _lastFailedQuestion = question;
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildToolbar(context),
              if (widget.sourceType != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Searching ${widget.sourceType!.toUpperCase()} records'),
                ),
              const SizedBox(height: 10),
              Expanded(child: _buildChatBody(context)),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.softGrey,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          size: 16, color: AppColors.primaryBlack),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                              color: AppColors.mainText, fontSize: 12),
                        ),
                      ),
                      if (_lastFailedQuestion != null)
                        TextButton(
                          onPressed: _isLoading
                              ? null
                              : () => _askQuestion(_lastFailedQuestion),
                          child: const Text('Retry'),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              _buildChatComposer(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Ask Recall',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.mainText,
              letterSpacing: -0.3,
            ),
          ),
        ),
        _DropdownPill(
          value: _selectedProject,
          maxWidth: 165,
          items: _projects
              .map((p) => DropdownMenuItem(
                    value: p,
                    child: Text(p, overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: (v) {
            if (v != null) {
              setState(() {
                _selectedProject = v;
                _selectedRecordIds.clear();
              });
              _loadProjectRecords();
            }
          },
        ),
        if (_projectRecords.isNotEmpty) ...[
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: _pickDocuments,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(0, 36),
              side: BorderSide(
                color: _selectedRecordIds.isEmpty
                    ? AppColors.border
                    : AppColors.primaryBlack,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: Text(
              _selectedRecordIds.isEmpty
                  ? 'All Docs'
                  : '${_selectedRecordIds.length} Doc${_selectedRecordIds.length == 1 ? '' : 's'}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.mainText,
              ),
            ),
          ),
        ],
        if (_turns.isNotEmpty) ...[
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'New chat',
            onPressed: () => setState(() => _turns.clear()),
            icon: const Icon(Icons.edit_square,
                size: 19, color: AppColors.mainText),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surfaceWhite,
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildChatBody(BuildContext context) {
    if (_turns.isEmpty && _pendingQuestion == null) {
      final starters = ProductCopy.questions;
      return Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryBlack,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.chat_bubble_outline,
                      size: 20, color: Colors.white),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Ask your project’s history',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mainText,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Ask a question or follow-up grounded in your preserved records.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: starters
                      .map((q) => OutlinedButton(
                            onPressed: () => _askQuestion(q),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 9),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            child: Text(
                              q,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.mainText,
                              ),
                            ),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final itemCount = _turns.length + (_pendingQuestion != null ? 1 : 0);

    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: itemCount,
      separatorBuilder: (context, index) => const SizedBox(height: 18),
      itemBuilder: (context, index) {
        if (_pendingQuestion != null && index == _turns.length) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _UserBubble(text: _pendingQuestion!),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _AiAvatar(),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: AppDecorations.elevatedCard(radius: 16),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primaryBlack,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Thinking...',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.secondaryText,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        }

        final turn = _turns[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _UserBubble(text: turn.question),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _AiAvatar(),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    decoration: AppDecorations.elevatedCard(radius: 16),
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Recall',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.mainText,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: turn.response.searchOnly
                                    ? AppColors.softGrey
                                    : AppColors.primaryBlack,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                turn.response.searchOnly
                                    ? 'Search-only'
                                    : turn.response.provider,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: turn.response.searchOnly
                                      ? AppColors.mainText
                                      : Colors.white,
                                ),
                              ),
                            ),
                            if (turn.response.insufficientEvidence)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.softGrey,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: const Text(
                                  'Insufficient Evidence',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.mainText,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (turn.response.searchOnly &&
                            turn.response.diagnostic != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _diagnosticLabel(turn.response.diagnostic!),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        SelectableText(
                          turn.response.answer,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.58,
                            color: AppColors.mainText,
                          ),
                        ),
                        if (turn.response.references.isNotEmpty) ...[
                          const Divider(height: 20, color: AppColors.border),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: turn.response.references.map((ref) {
                              final title =
                                  (ref['filename'] as String?) ??
                                      (ref['title'] as String?) ??
                                      'Source Record';
                              final location = ref['location'] as String?;
                              final label = (location != null &&
                                      location.isNotEmpty)
                                  ? '$title · $location'
                                  : title;
                              final recId =
                                  (ref['record_id'] as String?) ?? '';
                              return ActionChip(
                                avatar: const Icon(Icons.article_outlined,
                                    size: 14, color: AppColors.primaryBlack),
                                label: Text(
                                  label,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onPressed: recId.isEmpty
                                    ? null
                                    : () => showOriginalRecordDialog(
                                          context,
                                          apiService: widget.apiService,
                                          recordId: recId,
                                        ),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildChatComposer(BuildContext context) {
    return Container(
      decoration: AppDecorations.elevatedCard(radius: 20),
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _questionController,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            decoration: const InputDecoration(
              hintText: 'Ask anything about your records...',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 8),
            ),
            onSubmitted: (_) => _askQuestion(),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              PopupMenuButton<String>(
                tooltip: 'Quick actions',
                icon: const Icon(Icons.add,
                    size: 20, color: AppColors.secondaryText),
                onSelected: (value) {
                  if (value == 'clear') {
                    setState(() => _turns.clear());
                  } else {
                    _askQuestion(value);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'Why was the streaming ETL pipeline adopted?',
                    child: Text('Why was the ETL pipeline adopted?'),
                  ),
                  const PopupMenuItem(
                    value: 'What is the system latency?',
                    child: Text('What is the system latency?'),
                  ),
                  const PopupMenuItem(
                    value: 'What happened after that?',
                    child: Text('What happened after that?'),
                  ),
                  if (_turns.isNotEmpty)
                    const PopupMenuItem(
                      value: 'clear',
                      child: Text('New conversation'),
                    ),
                ],
              ),
              const SizedBox(width: 2),
              const Icon(Icons.auto_awesome,
                  size: 16, color: AppColors.primaryBlack),
              const SizedBox(width: 6),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedBrain,
                    isDense: true,
                    isExpanded: true,
                    icon: const Icon(Icons.keyboard_arrow_down,
                        size: 18, color: AppColors.secondaryText),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.mainText,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'auto',
                        child: Text('Auto (Both)',
                            overflow: TextOverflow.ellipsis),
                      ),
                      DropdownMenuItem(
                        value: 'adaption_labs',
                        child: Text('Adaption Labs',
                            overflow: TextOverflow.ellipsis),
                      ),
                      DropdownMenuItem(
                        value: 'gemini',
                        child:
                            Text('Gemini', overflow: TextOverflow.ellipsis),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedBrain = v);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Send message',
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : () => _askQuestion(),
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: AppColors.primaryBlack,
                      foregroundColor: Colors.white,
                      shape: const CircleBorder(),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.arrow_forward, size: 18),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  final String text;

  const _UserBubble({required this.text});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: const BoxDecoration(
          color: AppColors.primaryBlack,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
        ),
      ),
    );
  }
}

class _AiAvatar extends StatelessWidget {
  const _AiAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border),
      ),
      child: const Icon(Icons.auto_awesome,
          size: 15, color: AppColors.primaryBlack),
    );
  }
}

class _DropdownPill extends StatelessWidget {
  final String value;
  final double maxWidth;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;

  const _DropdownPill({
    required this.value,
    required this.maxWidth,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonHideUnderline(
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          isExpanded: true,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.mainText,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
