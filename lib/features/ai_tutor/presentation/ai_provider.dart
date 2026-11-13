import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/ai_tutor/data/ai_repository.dart';

final aiConversationsProvider = FutureProvider<List<AiConversationModel>>((ref) async {
  final repo = ref.watch(aiRepositoryProvider);
  return repo.getConversations();
});

class ChatStateNotifier extends StateNotifier<List<AiMessageModel>> {
  final AiRepository _repository;
  int? _conversationId;

  ChatStateNotifier(this._repository, this._conversationId, List<AiMessageModel> initialMessages) : super(initialMessages);

  void setConversationId(int id) {
    _conversationId = id;
  }

  Future<void> sendMessage(String text, String provider, String model) async {
    // Optimistic UI Update
    final userMsg = AiMessageModel(id: DateTime.now().millisecondsSinceEpoch, role: 'user', content: text);
    state = [...state, userMsg];

    try {
      final aiResponse = await _repository.sendMessage(
        conversationId: _conversationId,
        message: text,
        provider: provider,
        model: model,
      );
      state = [...state, aiResponse];
    } catch (e) {
      // Error handling UI omitted for brevity, could add an error message to state
    }
  }
}

final chatProvider = StateNotifierProvider.family<ChatStateNotifier, List<AiMessageModel>, AiConversationModel?>((ref, conversation) {
  final repo = ref.watch(aiRepositoryProvider);
  return ChatStateNotifier(repo, conversation?.id, conversation?.messages ?? []);
});
