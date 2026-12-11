import os
from typing import Optional
from dotenv import load_dotenv
load_dotenv()

from app.ai.provider_interface import BaseAiProvider
from app.ai.mock_provider import MockAiProvider
from app.ai.real_providers import GeminiProvider, OpenAiProvider, ClaudeProvider, OpenRouterProvider

def get_ai_provider(provider_name: Optional[str] = None) -> BaseAiProvider:
    """
    Factory function to return the correct AI provider instance.
    - If provider_name is 'openrouter', returns OpenRouterProvider with OPENROUTER_API_KEY.
      Never silently falls back to MockAiProvider if OpenRouter is selected.
    - If provider_name is omitted or 'default', defaults to AI_PROVIDER from env (openrouter).
    - MockAiProvider is preserved only for mock/offline testing or explicit mock selections.
    """
    provider_name = (provider_name or "").strip().lower()
    if not provider_name or provider_name in ["default", "auto"]:
        provider_name = os.getenv("AI_PROVIDER", "openrouter").strip().lower()

    if provider_name == "openrouter":
        openrouter_key = os.getenv("OPENROUTER_API_KEY")
        if not openrouter_key or not openrouter_key.strip():
            raise ValueError(
                "OPENROUTER_API_KEY is not configured in backend/.env. "
                "Please configure a valid OpenRouter API key to enable live AI responses."
            )
        default_model = os.getenv("OPENROUTER_MODEL", "openai/gpt-4o")
        return OpenRouterProvider(api_key=openrouter_key.strip(), default_model=default_model)

    elif provider_name == "openai":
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

    elif provider_name in ["mock", "photomath", "deepseek", "notebooklm", "grok"]:
        return MockAiProvider()

    # If an unknown provider name is supplied
    raise ValueError(f"AI provider '{provider_name}' is not recognized or configured.")
