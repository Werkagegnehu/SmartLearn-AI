from abc import ABC, abstractmethod
from typing import List, Dict

class BaseAiProvider(ABC):
    @abstractmethod
    def generate_response(self, model: str, messages: List[Dict[str, str]]) -> str:
        """
        Generate a text response given a list of message dictionaries.
        messages format: [{"role": "user", "content": "Hello!"}]
        """
        pass
