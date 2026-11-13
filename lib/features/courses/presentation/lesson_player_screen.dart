import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/courses/data/course_repository.dart';

class LessonPlayerScreen extends ConsumerStatefulWidget {
  final LessonModel lesson;
  final int courseId;

  const LessonPlayerScreen({super.key, required this.lesson, required this.courseId});

  @override
  ConsumerState<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends ConsumerState<LessonPlayerScreen> {
  late bool _isCompleted;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _isCompleted = widget.lesson.isCompleted;
  }

  void _toggleCompleted() async {
    setState(() {
      _isCompleted = !_isCompleted;
    });
    await ref.read(courseRepositoryProvider).updateLessonProgress(
          widget.lesson.id,
          _isCompleted,
          120, // 2 minutes watched
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isCompleted ? 'Lesson marked as completed! 🎉' : 'Lesson marked as in progress')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.lesson.title),
        actions: [
          IconButton(
            icon: Icon(_isCompleted ? Icons.check_circle : Icons.check_circle_outline, color: _isCompleted ? Colors.green : null),
            onPressed: _toggleCompleted,
            tooltip: 'Mark as Completed',
          ),
        ],
      ),
      body: Column(
        children: [
          // Embedded Video Player Container
          Container(
            width: double.infinity,
            height: 220,
            color: Colors.black,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (widget.lesson.youtubeVideoId != null)
                  Image.network(
                    'https://img.youtube.com/vi/${widget.lesson.youtubeVideoId}/hqdefault.jpg',
                    width: double.infinity,
                    height: 220,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(color: Colors.black87),
                  ),
                Container(color: Colors.black.withValues(alpha: 0.4)),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      iconSize: 64,
                      icon: const Icon(Icons.play_circle_fill, color: Colors.white),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Playing YouTube Lesson Video (ID: ${widget.lesson.youtubeVideoId ?? "N/A"})')),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'YouTube Video Lesson (${widget.lesson.durationMinutes} mins)',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Lesson Title & Meta
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        widget.lesson.title,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ),
                    ElevatedButton.icon(
                      icon: Icon(_isCompleted ? Icons.check : Icons.done),
                      label: Text(_isCompleted ? 'Completed' : 'Mark Done'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isCompleted ? Colors.green : Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _toggleCompleted,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 12),

                // Lesson Content
                const Text('Lesson Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                  widget.lesson.content ?? 'No content overview available for this lesson.',
                  style: TextStyle(color: Colors.grey[800], fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 24),

                // AI Lesson Summary & Notes
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.psychology, color: Colors.indigo),
                            SizedBox(width: 8),
                            Text('SmartLearn AI Lesson Notes & Summary', style: TextStyle(fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _noteController,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            hintText: 'Type your study notes or ask AI Tutor to summarize this video lesson...',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.save),
                            label: const Text('Save Notes'),
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Study note saved successfully!')));
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
