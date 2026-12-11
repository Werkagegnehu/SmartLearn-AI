import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/planner/data/study_repository.dart';
import 'package:smartlearn_ai/features/planner/presentation/planner_provider.dart';
import 'package:smartlearn_ai/features/planner/presentation/pomodoro_timer_view.dart';

class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  void _showAddTaskDialog() {
    final titleCtrl = TextEditingController();
    String priority = 'Medium';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(ctx.tr('add_study_task')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: ctx.tr('task_title_label'),
                  hintText: ctx.tr('task_title_hint'),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(ctx.tr('priority_colon')),
                  const SizedBox(width: 12),
                  DropdownButton<String>(
                    value: priority,
                    items: ['Low', 'Medium', 'High']
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(
                              ctx.tr(
                                p == 'High'
                                    ? 'priority_high'
                                    : p == 'Medium'
                                        ? 'priority_medium'
                                        : 'priority_low',
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => priority = v);
                    },
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('cancel'))),
            ElevatedButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isNotEmpty) {
                  await ref.read(studyRepositoryProvider).createTask(titleCtrl.text.trim(), priority);
                  ref.invalidate(studyTasksProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
                }
              },
              child: Text(ctx.tr('add_task')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('study_planner_pomodoro')),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(icon: const Icon(Icons.task_alt), text: context.tr('todo_tasks_tab')),
            Tab(icon: const Icon(Icons.style), text: context.tr('flashcard_decks_tab')),
            Tab(icon: const Icon(Icons.timer_outlined), text: context.tr('pomodoro_focus_tab')),
          ],
        ),
      ),
      floatingActionButton: _tabController.index == 0
          ? FloatingActionButton.extended(
              onPressed: _showAddTaskDialog,
              icon: const Icon(Icons.add_task),
              label: Text(context.tr('new_task')),
            )
          : null,
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTasksTab(),
          _buildFlashcardsTab(),
          const PomodoroTimerView(),
        ],
      ),
    );
  }

  Widget _buildTasksTab() {
    final tasksAsync = ref.watch(studyTasksProvider);

    return tasksAsync.when(
      data: (tasks) {
        if (tasks.isEmpty) {
          return Center(child: Text(context.tr('no_study_tasks')));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: tasks.length,
          itemBuilder: (context, index) {
            final task = tasks[index];
            final priorityLabel = switch (task.priority) {
              'Low' => context.tr('priority_low'),
              'High' => context.tr('priority_high'),
              'Medium' => context.tr('priority_medium'),
              _ => task.priority,
            };
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: IconButton(
                  icon: Icon(task.isCompleted ? Icons.check_circle : Icons.radio_button_unchecked),
                  color: task.isCompleted ? Colors.green : Colors.grey,
                  onPressed: task.isCompleted ? null : () async {
                    await ref.read(studyRepositoryProvider).completeTask(task.id);
                    ref.invalidate(studyTasksProvider);
                  },
                ),
                title: Text(task.title, style: TextStyle(decoration: task.isCompleted ? TextDecoration.lineThrough : null)),
                subtitle: Text(context.tr('priority_value', {'priority': priorityLabel})),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(child: Text(context.tr('error_with_msg', {'error': '$err'}))),
    );
  }

  Widget _buildFlashcardsTab() {
    final decksAsync = ref.watch(flashcardDecksProvider);

    return decksAsync.when(
      data: (decks) {
        if (decks.isEmpty) {
          return Center(child: Text(context.tr('no_flashcard_decks')));
        }
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.9,
          ),
          itemCount: decks.length,
          itemBuilder: (context, index) {
            final deck = decks[index];
            return Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: InkWell(
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => FlashcardReviewScreen(deck: deck)));
                },
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.style, size: 48, color: Colors.indigo),
                      const SizedBox(height: 12),
                      Text(deck.title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 8),
                      Text(context.tr('n_cards_count', {'count': '${deck.cards.length}'}), style: const TextStyle(color: Colors.indigo)),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(child: Text(context.tr('error_with_msg', {'error': '$err'}))),
    );
  }
}

class FlashcardReviewScreen extends ConsumerStatefulWidget {
  final FlashcardDeckModel deck;

  const FlashcardReviewScreen({super.key, required this.deck});

  @override
  ConsumerState<FlashcardReviewScreen> createState() => _FlashcardReviewScreenState();
}

class _FlashcardReviewScreenState extends ConsumerState<FlashcardReviewScreen> {
  int _currentIndex = 0;
  bool _isFlipped = false;

  void _scoreCard(int score) async {
    final currentCard = widget.deck.cards[_currentIndex];
    try {
      await ref.read(studyRepositoryProvider).reviewFlashcard(currentCard.id, score);
    } catch (_) {}

    if (_currentIndex < widget.deck.cards.length - 1) {
      if (mounted) {
        setState(() {
          _currentIndex++;
          _isFlipped = false;
        });
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr('deck_completed_snack')),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.deck.cards.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.deck.title)),
        body: Center(child: Text(context.tr('deck_empty'))),
      );
    }

    final currentCard = widget.deck.cards[_currentIndex];

    return Scaffold(
      appBar: AppBar(title: Text('${widget.deck.title} (${_currentIndex + 1}/${widget.deck.cards.length})')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _isFlipped = !_isFlipped),
                child: Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  color: _isFlipped ? Colors.indigo.withValues(alpha: 0.1) : Colors.white,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Text(
                        _isFlipped ? currentCard.backContent : currentCard.frontContent,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: _isFlipped ? FontWeight.normal : FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (!_isFlipped)
              Text(context.tr('tap_reveal_answer'))
            else
              Column(
                children: [
                  Text(context.tr('how_well_knew'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: () => _scoreCard(1),
                        child: Text(context.tr('again_btn'), style: const TextStyle(color: Colors.white)),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                        onPressed: () => _scoreCard(3),
                        child: Text(context.tr('hard_btn'), style: const TextStyle(color: Colors.white)),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                        onPressed: () => _scoreCard(5),
                        child: Text(context.tr('easy_btn'), style: const TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
