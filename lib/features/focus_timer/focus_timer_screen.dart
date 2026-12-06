import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  Timer? _timer;
  int _secondsRemaining = 25 * 60;
  final int _totalSeconds = 25 * 60;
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
      setState(() {
        _isRunning = false;
      });
    } else {
      setState(() {
        _isRunning = true;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_secondsRemaining > 0) {
          setState(() {
            _secondsRemaining--;
          });
        } else {
          _timer?.cancel();
          setState(() {
            _isRunning = false;
          });
        }
      });
    }
  }

  void _resetTimer(int minutes) {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _secondsRemaining = minutes * 60;
    });
  }

  String _formatTime(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(performanceProvider);
    final percent = (_secondsRemaining / _totalSeconds).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Focus Timer'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
        child: Column(
          children: [
            // Mode Selectors (Pomodoro, Deep Work, Short Break)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildModeTab('Pomodoro', 25),
                const SizedBox(width: 8),
                _buildModeTab('Deep Work', 50),
                const SizedBox(width: 8),
                _buildModeTab('Break', 5),
              ],
            ),
            const SizedBox(height: 32),

            // Deep Work Session Header & Active Tag
            AdaptiveBoxHolder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                  Text(
                    'SESSION: ${state.activeTimerTag}',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 36),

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
            const SizedBox(height: 40),

            // Timer Control Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AdaptiveBoxHolder(
                  width: 56,
                  height: 56,
                  color: AppColors.cardBackground,
                  border: Border.all(color: AppColors.border),
                  onTap: () => _resetTimer(25),
                  child: const Center(
                    child: Icon(
                      Icons.refresh_rounded,
                      color: AppColors.textSecondary,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                AdaptiveBoxHolder(
                  onTap: _toggleTimer,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 40,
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
            const SizedBox(height: 36),

            // Recent Session History
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Today's Focus History",
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),

            ...state.focusSessions.map((session) {
              return AdaptiveBoxHolder(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                      child: Text(
                        session.tagOrGoal,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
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
