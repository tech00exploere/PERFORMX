import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/adaptive_box_holder.dart';
import '../../shared/providers/performance_provider.dart';

class FocusTimerScreen extends ConsumerStatefulWidget {
  const FocusTimerScreen({super.key});

  @override
  ConsumerState<FocusTimerScreen> createState() => _FocusTimerScreenState();
}

class _FocusTimerScreenState extends ConsumerState<FocusTimerScreen> {
  static const Map<String, int> _modeMinutes = {
    'Pomodoro': 25,
    'Deep Work': 50,
    'Break': 5,
  };

  Timer? _timer;
  int _secondsRemaining = 25 * 60;
  int _totalSeconds = 25 * 60;
  DateTime? _targetEndTime;
  bool _isRunning = false;
  String _selectedMode = 'Pomodoro';

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      if (_targetEndTime != null) {
        final diff = _targetEndTime!.difference(DateTime.now()).inSeconds;
        _secondsRemaining = diff.clamp(0, _totalSeconds);
      }
      setState(() {
        _isRunning = false;
        _targetEndTime = null;
      });
    } else {
      if (_secondsRemaining <= 0) {
        _secondsRemaining = _totalSeconds;
      }
      _targetEndTime =
          DateTime.now().add(Duration(seconds: _secondsRemaining));
      setState(() {
        _isRunning = true;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final remaining =
            _targetEndTime!.difference(DateTime.now()).inSeconds;
        if (remaining > 0) {
          setState(() {
            _secondsRemaining = remaining;
          });
        } else {
          _timer?.cancel();
          setState(() {
            _secondsRemaining = 0;
            _isRunning = false;
            _targetEndTime = null;
          });
          _onTimerFinished();
        }
      });
    }
  }

  Future<void> _onTimerFinished() async {
    if (_selectedMode == 'Break') {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Break finished! Ready for your next focus session.'),
          backgroundColor: AppColors.primary,
        ),
      );
      return;
    }

    final mins = (_totalSeconds ~/ 60).clamp(1, 300);
    await _logFocusMinutes(mins);
  }

  Future<void> _logElapsedNow() async {
    final elapsedSeconds = _totalSeconds - _secondsRemaining;
    final mins = (elapsedSeconds / 60).ceil().clamp(1, 300);
    await _logFocusMinutes(mins);
    _resetTimer(_modeMinutes[_selectedMode] ?? 25);
  }

  Future<void> _logFocusMinutes(int mins) async {
    final notifier = ref.read(performanceProvider.notifier);
    final tag = ref.read(performanceProvider).activeTimerTag;
    try {
      await notifier.logFocusSession(
        tagOrGoal: tag,
        durationMinutes: mins,
        type: _selectedMode,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logged $mins mins for "$tag"'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to log focus session: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  void _resetTimer(int minutes) {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _targetEndTime = null;
      _totalSeconds = minutes * 60;
      _secondsRemaining = minutes * 60;
    });
  }

  Future<void> _showTagSelectorDialog() async {
    final state = ref.read(performanceProvider);
    final controller = TextEditingController(text: state.activeTimerTag);
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Focus Tag or Goal'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Session Label',
                  hintText: 'e.g. Learning Flutter',
                ),
              ),
              if (state.goals.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Or pick an active goal:',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: state.goals.map((g) {
                    return ActionChip(
                      label: Text(
                        g.title,
                        style: const TextStyle(fontSize: 11),
                      ),
                      backgroundColor: AppColors.cardSecondary,
                      onPressed: () => Navigator.pop(context, g.title),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.focusPurple,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (chosen != null && chosen.isNotEmpty) {
      ref.read(performanceProvider.notifier).updateTimerTag(chosen);
    }
  }

  String _formatTime(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(performanceProvider);
    final percent =
        _totalSeconds > 0 ? (_secondsRemaining / _totalSeconds).clamp(0.0, 1.0) : 0.0;
    final hasElapsed = _secondsRemaining < _totalSeconds && _selectedMode != 'Break';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Focus Timer'),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(performanceProvider.notifier).refresh(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            children: [
              // Mode Selectors (Pomodoro, Deep Work, Short Break)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: _modeMinutes.entries
                    .map(
                      (entry) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: _buildModeTab(entry.key, entry.value),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 28),

              // Editable Active Tag
              AdaptiveBoxHolder(
                onTap: _showTagSelectorDialog,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: AppColors.focusPurple.withValues(alpha: 0.15),
                border: Border.all(
                  color: AppColors.focusPurple.withValues(alpha: 0.4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.focusPurple,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'SESSION: ${state.activeTimerTag}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.edit_outlined,
                      color: AppColors.focusPurple,
                      size: 14,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Circular Countdown Timer Display
              CircularPercentIndicator(
                radius: 130.0,
                lineWidth: 12.0,
                percent: percent,
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _formatTime(_secondsRemaining),
                      style: const TextStyle(
                        fontSize: 52,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isRunning ? 'FOCUSING...' : 'READY',
                      style: TextStyle(
                        color: _isRunning
                            ? AppColors.success
                            : AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
                progressColor: AppColors.focusPurple,
                backgroundColor: AppColors.cardSecondary,
                circularStrokeCap: CircularStrokeCap.round,
                animation: false,
              ),
              const SizedBox(height: 36),

              // Timer Control Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AdaptiveBoxHolder(
                    width: 56,
                    height: 56,
                    color: AppColors.cardBackground,
                    border: Border.all(color: AppColors.border),
                    onTap: () =>
                        _resetTimer(_modeMinutes[_selectedMode] ?? 25),
                    child: const Center(
                      child: Icon(
                        Icons.refresh_rounded,
                        color: AppColors.textSecondary,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  AdaptiveBoxHolder(
                    onTap: _toggleTimer,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 36,
                      vertical: 18,
                    ),
                    color: _isRunning
                        ? AppColors.warning
                        : AppColors.focusPurple,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isRunning
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _isRunning ? 'PAUSE' : 'START FOCUS',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              if (hasElapsed) ...[
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: _logElapsedNow,
                  icon: const Icon(Icons.check_circle_outline,
                      color: AppColors.success),
                  label: const Text(
                    'Finish & Log Elapsed Time',
                    style: TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 32),

              // Recent Session History
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Recent Focus History',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              if (state.focusSessions.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'No focus sessions logged yet',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                )
              else
                ...state.focusSessions.map((session) {
                  final timeStr =
                      DateFormat('d MMM, HH:mm').format(session.completedAt.toLocal());
                  return AdaptiveBoxHolder(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    color: AppColors.cardBackground,
                    border: Border.all(color: AppColors.border),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.success,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                session.tagOrGoal,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                '${session.type} • $timeStr',
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${session.durationMinutes} mins',
                          style: const TextStyle(
                            color: AppColors.focusPurple,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeTab(String modeName, int minutes) {
    final isSelected = _selectedMode == modeName;
    return AdaptiveBoxHolder(
      onTap: () {
        setState(() {
          _selectedMode = modeName;
        });
        _resetTimer(minutes);
      },
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: isSelected ? AppColors.focusPurple : AppColors.cardBackground,
      border: Border.all(
        color: isSelected ? AppColors.focusPurple : AppColors.border,
      ),
      child: Text(
        modeName,
        style: TextStyle(
          color: isSelected ? Colors.white : AppColors.textSecondary,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          fontSize: 13,
        ),
      ),
    );
  }
}
