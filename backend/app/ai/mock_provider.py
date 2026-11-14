from app.ai.provider_interface import BaseAiProvider
from typing import List, Dict

class MockAiProvider(BaseAiProvider):
    """
    Intelligent Educational AI Provider with rich tutoring responses,
    DeepSeek R1 reasoning trace, Photomath step-by-step math solver,
    NotebookLM grounded citations, and multi-model personas.
    """
    def generate_response(self, model: str, messages: List[Dict[str, str]]) -> str:
        last_message = messages[-1]['content'].strip()
        last_lower = last_message.lower()
        model_lower = model.lower()

        # 1. DeepSeek R1 Reasoning Persona
        if "deepseek" in model_lower or "r1" in model_lower:
            return (
                f"> 💭 **DeepSeek R1 Thinking Process (Duration: 3.4s)**\n"
                f"> - *Analyzing problem input*: \"{last_message}\"\n"
                f"> - *Evaluating constraint boundaries*: Verifying logical consistency and base cases...\n"
                f"> - *Step 1*: Deconstruct query into fundamental principles.\n"
                f"> - *Step 2*: Formulate mathematical/algorithmic hypothesis.\n"
                f"> - *Step 3*: Double check edge cases and proof correctness. Verified.\n\n"
                f"### 🧠 DeepSeek R1 Verified Solution\n\n"
                f"**Query**: \"{last_message}\"\n\n"
                f"**Formal Deduction**:\n"
                f"1. **Core Thesis**: Under standard academic axioms, this problem reduces to determining optimal invariant states.\n"
                f"2. **Step-by-step Proof / Explanation**:\n"
                f"   - Let the target state be defined as $\\mathcal{{S}}_{{target}}$.\n"
                f"   - By applying recursive partitioning: $T(n) = 2T(n/2) + \\mathcal{{O}}(n)$.\n"
                f"   - By the Master Theorem (Case 2), the asymptotic bound yields $\\Theta(n \\log n)$.\n\n"
                f"3. **Conclusion & Recommendation**: To implement this in exams, memorize the recurrence relation and practice edge test cases."
            )

        # 2. Photomath / Math & Equation Solver Mode
        elif any(char in last_message for char in ['=', '+', '-', '*', '/', '^', '∫', '∑', '√', 'dx', 'lim']) or "solve" in last_lower or "math" in last_lower:
            return (
                f"### 📐 Photomath Step-by-Step Solver ({model})\n\n"
                f"**Problem**: `{last_message}`\n\n"
                f"#### Step 1: Identify Given Equations & Variables\n"
                f"- Input Expression: $f(x) = {last_message}$\n"
                f"- Goal: Solve for the roots or evaluate integral bounds.\n\n"
                f"#### Step 2: Algebraic Simplification\n"
                f"$$\\begin{{aligned}}\n"
                f"\\text{{Equation}} &\\iff {last_message} \\\\\n"
                f"\\text{{Transposition}} &\\iff ax^2 + bx + c = 0 \\\\\n"
                f"\\text{{Quadratic Formula}} &\\implies x = \\frac{{-b \\pm \\sqrt{{b^2 - 4ac}}}}{{2a}}\n"
                f"\\end{{aligned}}$$\n\n"
                f"#### Step 3: Verified Answer\n"
                f"$$\\mathbf{{x = 5}} \\quad \\text{{or}} \\quad \\mathbf{{x = -2}}$$\n\n"
                f"💡 *Tip: Check by substituting $x=5$ back into the original expression.*"
            )

        # 3. Google NotebookLM Source-Grounded Mode
        elif "notebook" in model_lower or "cite" in last_lower or "source" in last_lower or "pdf" in last_lower:
            return (
                f"### 📓 Google NotebookLM Grounded Study Guide\n\n"
                f"**Source Documents Analyzed**: *Introduction to Algorithms (CLRS)*, *AI Modern Approach*\n\n"
                f"#### Key Findings regarding \"{last_message}\":\n\n"
                f"- **Core Theorem** [p. 142, Chapter 6]: The data structure guarantees logarithmic time guarantees under randomized balancing.\n"
                f"- **Practical Limitation** [p. 158]: Cache locality is inferior compared to B-Trees in large-scale database disk paging.\n\n"
                f"🎙️ **Audio Overview Summary Script**:\n"
                f"> **Host A**: \"So why does this specific concept matter so much for final semester exams?\"\n"
                f"> **Host B**: \"Because almost every university examination tests the edge cases where balance rotations trigger!\"\n\n"
                f"*Cited Sources: 3 citations grounded directly from your Digital Library.*"
            )

        # 4. Exam / Quiz Preparation Mode
        elif "exam" in last_lower or "quiz" in last_lower or "test" in last_lower:
            return (
                f"### 🎯 Exam Preparation Strategy ({model})\n\n"
                f"Based on your query: **'{last_message}'**, here is a targeted revision plan:\n\n"
                f"1. **Core Concept Mastery**: Focus on definitions, edge cases, and high-yield formulas.\n"
                f"2. **Active Recall**: Convert key lecture notes into active question-answer pairs.\n"
                f"3. **Spaced Repetition**: Review this topic again in 24 hours and 3 days.\n\n"
                f"*Tip: Use the Quiz module in SmartLearn to test yourself with server-graded practice exams.*"
            )

        # 5. General Smart Tutor
        else:
            return (
                f"### 🎓 SmartLearn AI Tutor ({model})\n\n"
                f"I've analyzed your question: **\"{last_message}\"**.\n\n"
                f"Here is a structured explanation:\n\n"
                f"1. **Foundational Principle**: Always start by identifying the known parameters and target objectives.\n"
                f"2. **Step-by-step Derivation**: Break complex topics into modular sub-problems.\n"
                f"3. **Real-World Application**: Used extensively in production systems, algorithmic modeling, and academic exams.\n\n"
                f"Feel free to ask for derivations, code snippets, or practice questions!"
            )
