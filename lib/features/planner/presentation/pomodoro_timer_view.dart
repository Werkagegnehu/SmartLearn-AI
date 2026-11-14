import 'dart:async';
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/widgets/gradient_card.dart';

enum PomodoroMode {
  focus(25 * 60, 'Focus Session', Icons.psychology, AppColors.primary),
  shortBreak(5 * 60, 'Short Break', Icons.coffee, Colors.teal),
  longBreak(15 * 60, 'Long Break', Icons.beach_access, Colors.indigo);

  final int defaultSeconds;
  final String label;
  final IconData icon;
  final Color themeColor;

  const PomodoroMode(this.defaultSeconds, this.label, this.icon, this.themeColor);
}

class PomodoroTimerView extends StatefulWidget {
  const PomodoroTimerView({super.key});

  @override
  State<PomodoroTimerView> createState() => _PomodoroTimerViewState();
}

class _PomodoroTimerViewState extends State<PomodoroTimerView> {
  PomodoroMode _mode = PomodoroMode.focus;
  late int _secondsRemaining;
  bool _isRunning = false;
  Timer? _timer;
  int _completedSessions = 0;
  int _totalFocusMinutes = 0;

  @override
  void initState() {
    super.initState();
    _secondsRemaining = _mode.defaultSeconds;
  }

  void _switchMode(PomodoroMode newMode) {
    _timer?.cancel();
    setState(() {
      _mode = newMode;
      _secondsRemaining = newMode.defaultSeconds;
      _isRunning = false;
    });
  }

  void _toggleTimer() {
    if (_isRunning) {
      _pauseTimer();
    } else {
      _startTimer();
    }
  }

  void _startTimer() {
    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
        _onSessionComplete();
      }
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() => _isRunning = false);
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _secondsRemaining = _mode.defaultSeconds;
      _isRunning = false;
    });
  }

  void _onSessionComplete() {
    setState(() {
      _isRunning = false;
      if (_mode == PomodoroMode.focus) {
        _completedSessions++;
        _totalFocusMinutes += 25;
      }
    });

    // Alert dialog upon session end
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              _mode == PomodoroMode.focus ? Icons.celebration : Icons.alarm,
              color: AppColors.primary,
            ),
            const SizedBox(width: 8),
            Text(_mode == PomodoroMode.focus ? 'Focus Session Completed! 🎉' : 'Break Ended!'),
          ],
        ),
        content: Text(
          _mode == PomodoroMode.focus
              ? 'Awesome job! You completed a 25-minute Pomodoro study sprint. Take a 5-minute break.'
              : 'Break time is over! Ready to dive back into your studies?',
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              if (_mode == PomodoroMode.focus) {
                _switchMode(PomodoroMode.shortBreak);
              } else {
                _switchMode(PomodoroMode.focus);
              }
            },
            child: Text(_mode == PomodoroMode.focus ? 'Start 5m Break' : 'Start Focus Session'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatTime(int totalSeconds) {
    final minutes = (totalSeconds / 60).floor().toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final progress = 1.0 - (_secondsRemaining / _mode.defaultSeconds);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        children: [
          // Mode Toggle Chips
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: PomodoroMode.values.map((mode) {
              final isSelected = _mode == mode;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  avatar: Icon(mode.icon, size: 16, color: isSelected ? Colors.white : mode.themeColor),
                  label: Text(mode.label),
                  selected: isSelected,
                  selectedColor: mode.themeColor,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : null,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12.5,
                  ),
                  onSelected: (selected) {
                    if (selected) _switchMode(mode);
                  },
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 36),

          // Circular Timer Display
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 240,
                height: 240,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 12,
                  backgroundColor: _mode.themeColor.withOpacity(0.15),
                  valueColor: AlwaysStoppedAnimation<Color>(_mode.themeColor),
                  strokeCap: StrokeCap.round,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(_secondsRemaining),
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      color: _mode.themeColor,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isRunning ? 'FOCUSING' : 'PAUSED',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade500,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 36),

          // Controls Row (Start/Pause, Reset, Skip)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                iconSize: 28,
                padding: const EdgeInsets.all(16),
                icon: const Icon(Icons.refresh),
                tooltip: 'Reset Timer',
                onPressed: _resetTimer,
              ),
              const SizedBox(width: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _mode.themeColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  elevation: 4,
                ),
                icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow, size: 28),
                label: Text(
                  _isRunning ? 'Pause' : 'Start Focus',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                onPressed: _toggleTimer,
              ),
              const SizedBox(width: 20),
              IconButton.filledTonal(
                iconSize: 28,
                padding: const EdgeInsets.all(16),
                icon: const Icon(Icons.skip_next),
                tooltip: 'Skip to Next',
                onPressed: () {
                  if (_mode == PomodoroMode.focus) {
                    _switchMode(PomodoroMode.shortBreak);
                  } else {
                    _switchMode(PomodoroMode.focus);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 32),

          // Session Stats Mini Card
          GradientCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem('🍅 Pomodoros', '$_completedSessions completed'),
                Container(width: 1, height: 36, color: Colors.grey.withOpacity(0.3)),
                _buildStatItem('⏱️ Focus Time', '$_totalFocusMinutes mins today'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Ethiopian Academic Motivation Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.amber.withOpacity(0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.lightbulb_outline, color: Colors.amber, size: 24),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Study Hack: Complete 4 Pomodoro sessions (100 minutes) per subject to maximize long-term memory retention for national exams.',
                    style: TextStyle(fontSize: 12.5, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String title, String value) {
    return Column(
      children: [
        Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
      ],
    );
  }
}
