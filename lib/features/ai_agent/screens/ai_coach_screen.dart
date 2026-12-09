import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../../auth/providers/auth_provider.dart';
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
    final authState = ref.watch(authProvider);
    final agentMessages = state.messages.where((m) => !m.isUser);
    final lastAgentMsg = agentMessages.isNotEmpty ? agentMessages.last : null;

    late final String bannerText;
    late final String statusBadge;
    late final Color statusColor;
    if (!authState.isAuthenticated) {
      bannerText =
          'Sign in to connect Live Gemini RAG with your synced MongoDB metrics';
      statusBadge = 'AUTH NEEDED';
      statusColor = AppColors.warning;
    } else if (lastAgentMsg != null && lastAgentMsg.isFallback) {
      bannerText = lastAgentMsg.notice.isNotEmpty
          ? lastAgentMsg.notice
          : 'Fallback active: using rule-based coaching';
      statusBadge = 'OFFLINE';
      statusColor = AppColors.warning;
    } else if (state.isBackendRagReady == false) {
      bannerText = 'Cannot reach backend RAG service — offline rules active';
      statusBadge = 'OFFLINE';
      statusColor = AppColors.warning;
    } else if (state.isBackendRagReady == true ||
        (lastAgentMsg != null && !lastAgentMsg.isFallback)) {
      bannerText =
          'RAG Active: Live Gemini LLM synced with Goals, Focus & Track logs';
      statusBadge = 'LIVE RAG';
      statusColor = AppColors.success;
    } else {
      bannerText = 'Checking backend RAG & MongoDB context...';
      statusBadge = 'SYNCING';
      statusColor = AppColors.goalsCyan;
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
                  color: statusBadge == 'LIVE RAG'
                      ? AppColors.goalsCyan
                      : statusColor,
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
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        child: Column(
          crossAxisAlignment: message.isUser
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            AdaptiveBoxHolder(
              padding: const EdgeInsets.all(14),
              color: message.isUser
                  ? AppColors.primary
                  : AppColors.cardBackground,
              border: Border.all(
                color: message.isUser ? AppColors.primary : AppColors.border,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text,
                    style: TextStyle(
                      color: message.isUser
                          ? Colors.white
                          : AppColors.textPrimary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  if (!message.isUser && message.contextSources.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      children: message.contextSources.map((source) {
                        return AdaptiveBoxHolder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          color: AppColors.focusPurple.withValues(alpha: 0.15),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 10,
                                color: AppColors.focusPurple,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                source,
                                style: const TextStyle(
                                  color: AppColors.focusPurple,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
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
                      '${message.provider}: ${message.notice}',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              timeStr,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 10,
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
        child: AdaptiveBoxHolder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: AppColors.cardBackground,
          border: Border.all(color: AppColors.border),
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
                'Gemini LLM synthesizing RAG advice...',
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
