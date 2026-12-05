import 'package:flutter/material.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/features/ask_echo/question_model.dart';
import 'package:project_echo/services/api_service.dart';
import 'package:project_echo/widgets/record_detail_dialog.dart';

class _QaTurn {
  final String question;
  final AnswerResponse response;

  _QaTurn({required this.question, required this.response});
}

class AskEchoScreen extends StatefulWidget {
  final ApiService apiService;
  final String? initialQuestion;

  const AskEchoScreen({
    super.key,
    required this.apiService,
    this.initialQuestion,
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
  String _selectedBrain = 'auto';
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuestion != null && widget.initialQuestion!.isNotEmpty) {
      _questionController.text = widget.initialQuestion!;
    }
    _loadProjects();
  }

  @override
  void didUpdateWidget(covariant AskEchoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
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

  Future<void> _askQuestion([String? preset]) async {
    final question = (preset ?? _questionController.text).trim();
    if (question.isEmpty || _isLoading) return;

    final history = <ChatMessage>[];
    for (final turn in _turns) {
      history.add(ChatMessage(role: 'user', content: turn.question));
      history.add(ChatMessage(role: 'assistant', content: turn.response.answer));
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await widget.apiService.askQuestion(
        QuestionRequest(
          question: question,
          project: _selectedProject == 'All Projects' ? null : _selectedProject,
          history: history,
          aiProvider: _selectedBrain,
        ),
      );
      if (!mounted) return;
      _questionController.clear();
      setState(() {
        _turns.add(_QaTurn(question: question, response: response));
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context),
              const SizedBox(height: 14),
              Expanded(child: _buildConversationArea(context)),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.softGrey,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          size: 18, color: AppColors.primaryBlack),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                              color: AppColors.mainText, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _buildComposer(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ask Recall', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Natural-language Q&A and follow-ups grounded in your records.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DropdownButtonHideUnderline(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButton<String>(
                  value: _selectedBrain,
                  isDense: true,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: 'auto',
                      child: Text('Brain: Auto (Both)',
                          overflow: TextOverflow.ellipsis),
                    ),
                    DropdownMenuItem(
                      value: 'adaption_labs',
                      child: Text('Brain: Adaption Labs',
                          overflow: TextOverflow.ellipsis),
                    ),
                    DropdownMenuItem(
                      value: 'gemini',
                      child: Text('Brain: Gemini',
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedBrain = value);
                    }
                  },
                ),
              ),
            ),
            DropdownButtonHideUnderline(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButton<String>(
                  value: _selectedProject,
                  isDense: true,
                  isExpanded: true,
                  items: _projects
                      .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text(p, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedProject = value);
                    }
                  },
                ),
              ),
            ),
            if (_turns.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => setState(() => _turns.clear()),
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('New Chat'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildConversationArea(BuildContext context) {
    if (_turns.isEmpty) {
      final starters = [
        'Why was the streaming ETL pipeline adopted?',
        'What is the system latency?',
        'What happened after that?',
      ];
      return Center(
        child: SingleChildScrollView(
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
                  child: const Icon(Icons.auto_awesome,
                      size: 30, color: AppColors.primaryBlack),
                ),
                const SizedBox(height: 14),
                Text('Ask anything about your projects',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Answers include clickable references to the original preserved records.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: starters
                      .map((q) => ActionChip(
                            avatar: const Icon(Icons.arrow_forward,
                                size: 14, color: AppColors.primaryBlack),
                            label: Text(q),
                            onPressed: () => _askQuestion(q),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      controller: _scrollController,
      itemCount: _turns.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final turn = _turns[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 640),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: const BoxDecoration(
                  color: AppColors.primaryBlack,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(14),
                    bottomLeft: Radius.circular(14),
                    bottomRight: Radius.circular(4),
                  ),
                ),
                child: Text(
                  turn.question,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 14, height: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: AppDecorations.elevatedCard(radius: 14),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: turn.response.searchOnly
                              ? AppColors.softGrey
                              : AppColors.primaryBlack,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              turn.response.searchOnly
                                  ? Icons.search
                                  : Icons.auto_awesome,
                              size: 13,
                              color: turn.response.searchOnly
                                  ? AppColors.mainText
                                  : Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                turn.response.searchOnly
                                    ? 'Search-only fallback'
                                    : 'Live AI (${turn.response.provider})',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: turn.response.searchOnly
                                      ? AppColors.mainText
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (turn.response.insufficientEvidence)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.softGrey,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Text(
                            'Insufficient Evidence',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.mainText,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    turn.response.answer,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: AppColors.mainText,
                    ),
                  ),
                  if (turn.response.references.isNotEmpty) ...[
                    const Divider(height: 22, color: AppColors.border),
                    Text(
                      'Sources (tap to inspect original):',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: turn.response.references.map((ref) {
                        final title =
                            (ref['title'] as String?) ?? 'Source Record';
                        final recId = (ref['record_id'] as String?) ?? '';
                        return ActionChip(
                          avatar: const Icon(Icons.article_outlined,
                              size: 16, color: AppColors.primaryBlack),
                          label: Text(title),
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
          ],
        );
      },
    );
  }

  Widget _buildComposer(BuildContext context) {
    return Container(
      decoration: AppDecorations.elevatedCard(radius: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _questionController,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.send,
              decoration: const InputDecoration(
                hintText:
                    'Ask a question or follow-up (e.g. "What happened after that?")',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onSubmitted: (_) => _askQuestion(),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: _isLoading ? null : () => _askQuestion(),
            icon: _isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.arrow_forward, size: 16),
            label: const Text('Ask'),
          ),
        ],
      ),
    );
  }
}
