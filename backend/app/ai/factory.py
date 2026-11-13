import os
from app.ai.provider_interface import BaseAiProvider
from app.ai.mock_provider import MockAiProvider

def get_ai_provider(provider_name: str) -> BaseAiProvider:
    """
    Factory function to return the correct AI provider instance.
    For this phase, if no valid API key is present in env, we fall back to a MockProvider
    to ensure the architecture works without requiring real API billing.
    """
    provider_name = provider_name.lower()

    if provider_name == "openai" and os.getenv("OPENAI_API_KEY"):
        # We would instantiate real OpenAI provider here.
        # Using mock fallback for safety if key is missing.
        return MockAiProvider()
    elif provider_name == "gemini" and os.getenv("GEMINI_API_KEY"):
        return MockAiProvider()
    elif provider_name == "claude" and os.getenv("ANTHROPIC_API_KEY"):
        return MockAiProvider()

    # Fallback / Default
    return MockAiProvider()
