import os
from dotenv import load_dotenv
load_dotenv()

from app.ai.provider_interface import BaseAiProvider
from app.ai.mock_provider import MockAiProvider
from app.ai.real_providers import GeminiProvider, OpenAiProvider, ClaudeProvider

def get_ai_provider(provider_name: str) -> BaseAiProvider:
    """
    Factory function to return the correct AI provider instance.
    If a valid provider API key is present in env, instantiates the real provider;
    otherwise falls back to intelligent educational MockAiProvider.
    """
    provider_name = (provider_name or "").lower()
    if not provider_name or provider_name in ["default", "auto"]:
        provider_name = os.getenv("AI_PROVIDER", "openai").lower()

    if provider_name == "openai" or (provider_name in ["default", "auto"] and os.getenv("OPENAI_API_KEY")):
        openai_key = os.getenv("OPENAI_API_KEY")
        if openai_key and openai_key.strip():
            return OpenAiProvider(openai_key.strip())
        return MockAiProvider()

    elif provider_name == "gemini":
        gemini_key = os.getenv("GEMINI_API_KEY")
        if gemini_key and gemini_key.strip():
            return GeminiProvider(gemini_key.strip())
        return MockAiProvider()

    elif provider_name == "claude":
        claude_key = os.getenv("ANTHROPIC_API_KEY")
        if claude_key and claude_key.strip():
            return ClaudeProvider(claude_key.strip())
        return MockAiProvider()

    # Fallback / Default (DeepSeek, Photomath, NotebookLM, Grok, Mock)
    return MockAiProvider()
