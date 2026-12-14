import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/ai_message.dart';
import '../providers/ai_agent_provider.dart';

class AICoachScreen extends ConsumerStatefulWidget {
  const AICoachScreen({super.key});

  @override
  ConsumerState<AICoachScreen> createState() => _AICoachScreenState();
}

class _AICoachScreenState extends ConsumerState<AICoachScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || ref.read(aiAgentProvider).isLoading) return;
    _inputController.clear();
    ref.read(aiAgentProvider.notifier).sendQuery(trimmed);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiAgentProvider);
    final agentMessages = state.messages.where((m) => !m.isUser);
    final lastAgentMsg = agentMessages.isNotEmpty ? agentMessages.last : null;

    late final String bannerText;
    late final String statusBadge;
    late final Color statusColor;
    if (lastAgentMsg != null && lastAgentMsg.isFallback) {
      bannerText = lastAgentMsg.notice.isNotEmpty
          ? lastAgentMsg.notice
          : 'Powered by PERFORMX Smart AI Engine';
      statusBadge = 'PERFORMX AI';
      statusColor = AppColors.primary;
    } else if (state.isBackendRagReady == false) {
      bannerText = 'PERFORMX Smart AI Engine active (Local-First Context Pipeline)';
      statusBadge = 'PERFORMX AI';
      statusColor = AppColors.primary;
    } else if (state.isBackendRagReady == true ||
        (lastAgentMsg != null && !lastAgentMsg.isFallback)) {
      bannerText =
          'AI Coach Ready: Local productivity snapshot synced with PERFORMX proxy';
      statusBadge = 'LIVE AI';
      statusColor = AppColors.accentSage;
    } else {
      bannerText = 'PERFORMX AI Growth Coach initialized';
      statusBadge = 'READY';
      statusColor = AppColors.accentIris;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 20),
            SizedBox(width: 8),
            Text('AI Growth & Performance Coach'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Clear Conversation',
            icon: const Icon(Icons.refresh_rounded),
            color: AppColors.textMuted,
            onPressed: () {
              ref.read(aiAgentProvider.notifier).clearConversation();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // RAG Context Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.cardBackground,
              border: Border(
                bottom: BorderSide(color: AppColors.border),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.psychology_outlined,
                  color: statusColor,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    bannerText,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                AdaptiveBoxHolder(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  color: statusColor.withValues(alpha: 0.15),
                  child: Text(
                    statusBadge,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Messages List
          Expanded(
            child: state.messages.isEmpty && !state.isLoading
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AdaptiveBoxHolder(
                            width: 60,
                            height: 60,
                            color: AppColors.primary.withValues(alpha: 0.15),
                            child: const Center(
                              child: Icon(
                                Icons.auto_awesome_rounded,
                                color: AppColors.primary,
                                size: 30,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'PERFORMX AI Growth Coach',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Ask any productivity question or select a quick prompt below to launch your conversation.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount:
                        state.messages.length + (state.isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index < state.messages.length) {
                        final msg = state.messages[index];
                        return _ChatMessageBubble(message: msg);
                      } else {
                        return const _AILoadingBubble();
                      }
                    },
                  ),
          ),

          // Quick Prompt Suggestions
          if (state.activeSuggestions.isNotEmpty)
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: state.activeSuggestions.length,
                itemBuilder: (context, index) {
                  final suggestion = state.activeSuggestions[index];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ActionChip(
                      backgroundColor: AppColors.cardBackground,
                      side: const BorderSide(color: AppColors.border),
                      label: Text(
                        suggestion,
                        style: const TextStyle(
                          color: AppColors.primaryLight,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => _sendMessage(suggestion),
                    ),
                  );
                },
              ),
            ),

          const SizedBox(height: 8),

          // Chat Input Bar
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppColors.cardBackground,
              border: Border(
                top: BorderSide(color: AppColors.border),
              ),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: const InputDecoration(
                        hintText: 'Ask your AI Coach for growth guidance...',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onSubmitted: state.isLoading ? null : _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AdaptiveBoxHolder(
                    width: 44,
                    height: 44,
                    color: state.isLoading
                        ? AppColors.primary.withValues(alpha: 0.45)
                        : AppColors.primary,
                    onTap: state.isLoading
                        ? null
                        : () => _sendMessage(_inputController.text),
                    child: const Center(
                      child: Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatMessageBubble extends StatelessWidget {
  final AIMessage message;

  const _ChatMessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('hh:mm a').format(message.timestamp);

    return Align(
      alignment:
          message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.88,
        ),
        decoration: BoxDecoration(
          color: message.isUser
              ? AppColors.primary
              : AppColors.cardBackground,
          borderRadius: BorderRadius.circular(12), // Clean Rectangular Card
          border: Border.all(
            color: message.isUser ? AppColors.primaryLight : AppColors.border,
            width: 1,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              message.text,
              style: TextStyle(
                color: message.isUser
                    ? AppColors.textOnPrimary
                    : AppColors.textPrimary,
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
            if (!message.isUser && message.contextSources.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: message.contextSources.map((source) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentIris.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppColors.accentIris.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          size: 11,
                          color: AppColors.accentIris,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          source,
                          style: const TextStyle(
                            color: AppColors.accentIris,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
            if (!message.isUser && message.notice.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                message.notice,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                timeStr,
                style: TextStyle(
                  color: message.isUser
                      ? AppColors.textOnPrimary.withValues(alpha: 0.7)
                      : AppColors.textMuted,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AILoadingBubble extends StatelessWidget {
  const _AILoadingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 10),
              Text(
                'Synthesizing growth advice...',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
