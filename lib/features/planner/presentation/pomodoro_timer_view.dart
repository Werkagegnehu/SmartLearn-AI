import 'dart:async';
import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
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
            Text(_mode == PomodoroMode.focus ? ctx.tr('focus_session_completed') : ctx.tr('break_ended')),
          ],
        ),
        content: Text(
          _mode == PomodoroMode.focus
              ? ctx.tr('focus_completed_desc')
              : ctx.tr('break_ended_desc'),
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
            child: Text(_mode == PomodoroMode.focus ? ctx.tr('start_5m_break') : ctx.tr('start_focus_session')),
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
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    // Smaller dial on compact phones (< 640px height or narrow phones)
    final isCompact = screenHeight < 700 || screenWidth < 380;
    final dialSize = isCompact ? 180.0 : 220.0;
    final timerFontSize = isCompact ? 38.0 : 48.0;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, isCompact ? 8 : 14, 16, 28),
      child: Column(
        children: [
          // ── Mode Toggle Chips ──────────────────────────────────────────
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: PomodoroMode.values.map((mode) {
              final isSelected = _mode == mode;
              final modeLabel = switch (mode) {
                PomodoroMode.focus      => context.tr('pomodoro_focus_session'),
                PomodoroMode.shortBreak => context.tr('pomodoro_short_break'),
                PomodoroMode.longBreak  => context.tr('pomodoro_long_break'),
              };
              return ChoiceChip(
                avatar: Icon(mode.icon, size: 15, color: isSelected ? Colors.white : mode.themeColor),
                label: Text(modeLabel, overflow: TextOverflow.ellipsis),
                selected: isSelected,
                selectedColor: mode.themeColor,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : null,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 12,
                ),
                onSelected: (selected) {
                  if (selected) _switchMode(mode);
                },
              );
            }).toList(),
          ),
          SizedBox(height: isCompact ? 16 : 22),

          // ── Circular Timer ─────────────────────────────────────────────
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: dialSize,
                height: dialSize,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 10,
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
                      fontSize: timerFontSize,
                      fontWeight: FontWeight.w900,
                      color: _mode.themeColor,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isRunning ? context.tr('status_focusing') : context.tr('status_paused'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade500,
                      letterSpacing: 1.4,
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: isCompact ? 16 : 22),

          // ── Controls Row ───────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                iconSize: 22,
                padding: EdgeInsets.all(isCompact ? 10 : 14),
                icon: const Icon(Icons.refresh),
                tooltip: context.tr('reset_timer'),
                onPressed: _resetTimer,
              ),
              const SizedBox(width: 12),
              Flexible(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _mode.themeColor,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 18 : 24,
                      vertical: isCompact ? 12 : 14,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    elevation: 4,
                  ),
                  icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow, size: 24),
                  label: Text(
                    _isRunning ? context.tr('pause') : context.tr('start_focus'),
                    style: TextStyle(fontSize: isCompact ? 14 : 16, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                  onPressed: _toggleTimer,
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filledTonal(
                iconSize: 22,
                padding: EdgeInsets.all(isCompact ? 10 : 14),
                icon: const Icon(Icons.skip_next),
                tooltip: context.tr('skip_to_next'),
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
          SizedBox(height: isCompact ? 16 : 22),

          // ── Session Stats Card ─────────────────────────────────────────
          GradientCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _buildStatItem(
                      Icons.local_fire_department_rounded,
                      Colors.deepOrangeAccent,
                      'Pomodoros',
                      '$_completedSessions completed',
                    ),
                  ),
                  VerticalDivider(color: Colors.grey.withOpacity(0.3), width: 1, thickness: 1),
                  Expanded(
                    child: _buildStatItem(
                      Icons.timer_outlined,
                      AppColors.primary,
                      'Focus Time',
                      '$_totalFocusMinutes mins today',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // ── Motivation Tip ─────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.amber.withOpacity(0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline, color: Colors.amber, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr('study_hack_pomodoro'),
                    style: const TextStyle(fontSize: 12, height: 1.4),
                    overflow: TextOverflow.visible,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(IconData icon, Color iconColor, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}
