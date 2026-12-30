import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../models/chat_message.dart';
import '../../services/chat_intent_engine.dart';
import '../../state/app_state.dart';
import '../../widgets/filter_chips.dart';
import '../../widgets/layout.dart';
import '../place_detail_screen.dart';

/// Assistant conversationnel (F04, chatbot RAG) : historique, lieux cités
/// cliquables, questions de départ et saisie. Les réponses proviennent du
/// backend FastAPI (sources citées) ou du moteur local ancré sur les lieux.
class AssistantTab extends StatefulWidget {
  const AssistantTab({super.key});

  @override
  State<AssistantTab> createState() => _AssistantTabState();
}

class _AssistantTabState extends State<AssistantTab> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  String? _contextCity;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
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

  Future<void> _send([String? preset]) async {
    final state = context.read<AppState>();
    if (state.chatLoading) return;
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty) return;
    if (preset == null) _controller.clear();
    // La ville citée dans la question prime sur la puce : on aligne l'état
    // de l'interface sur la ville réellement utilisée pour la réponse.
    final mentioned = ChatIntentEngine.mentionedCities(text);
    final effectiveContextCity = mentioned.length == 1
        ? mentioned.first
        : (mentioned.length > 1 ? null : _contextCity);
    if (effectiveContextCity != _contextCity) {
      setState(() => _contextCity = effectiveContextCity);
    }
    final pending = state.sendChat(text, city: _contextCity);
    _scrollToBottom();
    await pending;
    if (!mounted) return;
    _scrollToBottom();
  }

  String _cleanMarkdown(String text) => text.replaceAll('**', '').trim();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final en = context.isEn;
    final history = state.chatHistory;
    final suggestions = [
      context.tr('suggestion_q1'),
      context.tr('suggestion_q2'),
      context.tr('suggestion_q3'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: FrameAppBarTitle(
          context.tr('assistant_title'),
          maxWidth: AppTheme.readingMaxWidth,
        ),
        actions: [
          if (history.isNotEmpty)
            IconButton(
              tooltip: context.tr('assistant_clear_history'),
              onPressed: state.chatLoading ? null : state.clearChatHistory,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          maxWidth: AppTheme.readingMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: AdaptiveChipBar(
                  wrapBreakpoint: 620,
                  children: [
                    ChoiceChip(
                      label: Text(context.tr('assistant_all_cities')),
                      selected: _contextCity == null,
                      onSelected: (_) => setState(() => _contextCity = null),
                    ),
                    ...AppConstants.cities.map(
                      (city) => ChoiceChip(
                        label: Text(city),
                        selected: _contextCity == city,
                        onSelected: (_) =>
                            setState(() => _contextCity = city),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: history.isEmpty
                    ? _EmptyConversation(
                        title: context.tr('assistant_welcome_title'),
                        subtitle: context.tr('assistant_subtitle'),
                        hint: context.tr('assistant_empty_history'),
                        suggestions: suggestions,
                        onSuggestion: (q) => _send(q),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final bubbleMaxWidth = (constraints.maxWidth * 0.86)
                              .clamp(0.0, 620.0);
                          return ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                            itemCount:
                                history.length + (state.chatLoading ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= history.length) {
                                return _ThinkingBubble(
                                  label: context.tr('assistant_thinking'),
                                );
                              }
                              return _messageBubble(
                                context,
                                history[index],
                                en,
                                bubbleMaxWidth,
                              );
                            },
                          );
                        },
                      ),
              ),
              if (state.apiOnline == false && history.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Text(
                    context.tr('assistant_local_fallback_note'),
                    style: const TextStyle(
                      fontFamily: AppTheme.bodyFont,
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: context.tr('assistant_input_hint'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filled(
                      tooltip: context.tr('send_message'),
                      onPressed: state.chatLoading ? null : () => _send(),
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.accentDark,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: AppTheme.surfaceVariant,
                        disabledForegroundColor: AppTheme.textSecondary,
                        minimumSize: const Size(52, 52),
                        maximumSize: const Size(52, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_upward),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageBubble(
    BuildContext context,
    ChatMessage message,
    bool en,
    double maxWidth,
  ) {
    final isUser = message.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: isUser ? AppTheme.ink : AppTheme.surface,
          borderRadius: BorderRadius.circular(22).copyWith(
            bottomLeft:
                isUser ? const Radius.circular(22) : const Radius.circular(6),
            bottomRight:
                isUser ? const Radius.circular(6) : const Radius.circular(22),
          ),
          border: isUser ? null : Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _cleanMarkdown(message.text),
              style: TextStyle(
                fontFamily: AppTheme.bodyFont,
                color: isUser ? AppTheme.onDark : AppTheme.textPrimary,
                fontSize: 14.5,
                height: 1.6,
              ),
            ),
            if (!isUser && message.sources.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Text(
                en ? 'Sources' : 'Sources',
                style: const TextStyle(
                  fontFamily: AppTheme.bodyFont,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: message.sources.map<Widget>((source) {
                  return _SourceChip(
                    label: '${source.name(en)} · ${source.city}',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              PlaceDetailScreen(placeId: source.placeId),
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Lien vers un lieu cité comme source.
class _SourceChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _SourceChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 38, maxWidth: 300),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 16,
                  color: AppTheme.accentDark,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTheme.bodyFont,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ouverture de l'assistant : une question claire et des points de départ.
class _EmptyConversation extends StatelessWidget {
  final String title;
  final String subtitle;
  final String hint;
  final List<String> suggestions;
  final ValueChanged<String> onSuggestion;

  const _EmptyConversation({
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.suggestions,
    required this.onSuggestion,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.displaySmall),
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: const TextStyle(
              fontFamily: AppTheme.bodyFont,
              fontSize: 14.5,
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),
          GroupLabel(hint),
          const SizedBox(height: 8),
          for (final question in suggestions) ...[
            Material(
              color: AppTheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSuggestion(question),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppTheme.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          question,
                          style: const TextStyle(
                            fontFamily: AppTheme.bodyFont,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// Bulle d'attente pendant la génération de la réponse.
class _ThinkingBubble extends StatelessWidget {
  final String label;

  const _ThinkingBubble({required this.label});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20)
              .copyWith(bottomLeft: const Radius.circular(4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              height: 16,
              width: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
