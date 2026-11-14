import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/videos/data/video_repository.dart';

final selectedVideoCategoryProvider = StateProvider<String>((ref) => 'All');

final videoListProvider = FutureProvider<List<VideoModel>>((ref) async {
  final repo = ref.watch(videoRepositoryProvider);
  final category = ref.watch(selectedVideoCategoryProvider);
  return repo.getVideos(category: category);
});
