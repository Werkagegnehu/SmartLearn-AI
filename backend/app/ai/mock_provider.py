from app.ai.provider_interface import BaseAiProvider
from typing import List, Dict

class MockAiProvider(BaseAiProvider):
    """
    Mock AI Provider used for local development and testing when API keys are not present.
    """
    def generate_response(self, model: str, messages: List[Dict[str, str]]) -> str:
        last_message = messages[-1]['content']
        return f"[Mock {model} Response] You said: '{last_message}'. As an AI, I am functioning correctly via the unified provider abstraction."
