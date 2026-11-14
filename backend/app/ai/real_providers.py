import os
import json
import urllib.request
import urllib.error
from typing import List, Dict
from app.ai.provider_interface import BaseAiProvider
from app.ai.mock_provider import MockAiProvider

class GeminiProvider(BaseAiProvider):
    """
    Real Google Gemini provider via official Google AI REST API.
    Falls back gracefully to intelligent mock provider if API key is invalid or network fails.
    """
    def __init__(self, api_key: str):
        self.api_key = api_key

    def generate_response(self, model: str, messages: List[Dict[str, str]]) -> str:
        # Default to gemini-1.5-flash or gemini-2.0-flash
        gemini_model = model if "gemini" in model else "gemini-1.5-flash"
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{gemini_model}:generateContent?key={self.api_key}"
        
        # Format messages for Gemini API
        contents = []
        for msg in messages:
            role = "user" if msg["role"] == "user" else "model"
            contents.append({
                "role": role,
                "parts": [{"text": msg["content"]}]
            })

        payload = {
            "contents": contents,
            "generationConfig": {
                "temperature": 0.7,
                "maxOutputTokens": 2048,
            }
        }

        try:
            req = urllib.request.Request(
                url,
                data=json.dumps(payload).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST"
            )
            with urllib.request.urlopen(req, timeout=12) as response:
                res_data = json.loads(response.read().decode("utf-8"))
                candidates = res_data.get("candidates", [])
                if candidates:
                    parts = candidates[0].get("content", {}).get("parts", [])
                    if parts:
                        return parts[0].get("text", "")
            return MockAiProvider().generate_response(model, messages)
        except Exception:
            # Resilient fallback to MockAiProvider with Ethiopian educational grounding
            return MockAiProvider().generate_response(model, messages)


class OpenAiProvider(BaseAiProvider):
    """
    Real OpenAI provider via standard Chat Completions REST API.
    Falls back gracefully to intelligent mock provider if API key is invalid or network fails.
    """
    def __init__(self, api_key: str):
        self.api_key = api_key

    def generate_response(self, model: str, messages: List[Dict[str, str]]) -> str:
        url = "https://api.openai.com/v1/chat/completions"
        payload = {
            "model": model if "gpt" in model else "gpt-4o-mini",
            "messages": messages,
            "temperature": 0.7,
            "max_tokens": 2048,
        }

        try:
            req = urllib.request.Request(
                url,
                data=json.dumps(payload).encode("utf-8"),
                headers={
                    "Content-Type": "application/json",
                    "Authorization": f"Bearer {self.api_key}"
                },
                method="POST"
            )
            with urllib.request.urlopen(req, timeout=12) as response:
                res_data = json.loads(response.read().decode("utf-8"))
                choices = res_data.get("choices", [])
                if choices:
                    return choices[0].get("message", {}).get("content", "")
            return MockAiProvider().generate_response(model, messages)
        except Exception:
            return MockAiProvider().generate_response(model, messages)


class ClaudeProvider(BaseAiProvider):
    """
    Real Anthropic Claude provider via Messages API.
    Falls back gracefully to intelligent mock provider if API key is invalid or network fails.
    """
    def __init__(self, api_key: str):
        self.api_key = api_key

    def generate_response(self, model: str, messages: List[Dict[str, str]]) -> str:
        url = "https://api.anthropic.com/v1/messages"
        claude_model = model if "claude" in model else "claude-3-5-sonnet-20241022"

        formatted = []
        for msg in messages:
            formatted.append({
                "role": "user" if msg["role"] == "user" else "assistant",
                "content": msg["content"]
            })

        payload = {
            "model": claude_model,
            "max_tokens": 2048,
            "messages": formatted,
        }

        try:
            req = urllib.request.Request(
                url,
                data=json.dumps(payload).encode("utf-8"),
                headers={
                    "Content-Type": "application/json",
                    "x-api-key": self.api_key,
                    "anthropic-version": "2023-06-01"
                },
                method="POST"
            )
            with urllib.request.urlopen(req, timeout=12) as response:
                res_data = json.loads(response.read().decode("utf-8"))
                content = res_data.get("content", [])
                if content and isinstance(content, list):
                    return content[0].get("text", "")
            return MockAiProvider().generate_response(model, messages)
        except Exception:
            return MockAiProvider().generate_response(model, messages)
