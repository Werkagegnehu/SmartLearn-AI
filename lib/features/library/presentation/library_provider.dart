import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/library/data/library_repository.dart';

final documentsListProvider = FutureProvider.family<List<DocumentModel>, Map<String, dynamic>?>((ref, params) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getDocuments(
    search: params?['search'] as String?,
    category: params?['category'] as String?,
    isBook: params?['is_book'] as bool?,
  );
});
