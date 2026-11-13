import os

class MockEmbeddingProvider:
    """
    Mock embedding provider for local development/testing without API keys.
    Returns a dummy 1536-dimensional vector for pgvector storage.
    """
    def generate_embedding(self, text: str) -> list[float]:
        # Return a deterministic-ish mock vector of length 1536
        val = sum(ord(c) for c in text) % 100 / 100.0
        return [val] * 1536

def get_embedding_provider():
    # In production, check for OPENAI_API_KEY and return real OpenAIEmbeddings provider
    # Fallback to mock
    return MockEmbeddingProvider()
