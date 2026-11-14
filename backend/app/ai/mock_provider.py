import re
from app.ai.provider_interface import BaseAiProvider
from typing import List, Dict

class MockAiProvider(BaseAiProvider):
    """
    Intelligent Educational AI Provider with rich tutoring responses,
    Ethiopian curriculum grounding (Grade 9-12 & University),
    multilingual capability (English, Amharic, Afaan Oromo, Tigrinya),
    DeepSeek R1 reasoning trace, Photomath step-by-step math solver,
    NotebookLM grounded citations, and multi-model personas.
    """
    def generate_response(self, model: str, messages: List[Dict[str, str]]) -> str:
        last_message = messages[-1]['content'].strip()
        last_lower = last_message.lower()
        model_lower = model.lower()

        # Check for Ethiopian scripts / languages
        has_ethiopic = bool(re.search(r'[\u1200-\u137F]', last_message))
        is_afaan_oromo = any(w in last_lower for w in ['akkam', 'barsiisaa', 'barnoota', 'oromo', 'gaaffii'])
        is_tigrinya = any(w in last_lower for w in ['ከመይ', 'ሰላማት', 'ትግርኛ', 'ይቕሬታ', 'ደሓን'])

        # Multilingual handling
        if has_ethiopic:
            if is_tigrinya:
                return (
                    f"### 🎓 SmartLearn AI መምህር (ትግርኛ) — {model}\n\n"
                    f"ንዝሓተትኩምዎ ሕቶ ተንቲነዮ ኣለኹ፡ **\"{last_message}\"**\n\n"
                    f"#### 1. መሰረታዊ ትሕዝቶ\n"
                    f"እዚ ትምህርታዊ ኣርእስቲ ኣብ ስርዓተ ትምህርቲ ኢትዮጵያ ወሳኒ ተራ ዘለዎ ኮይኑ፡ ንፈተናታት ዝሕግዙ ኣገደስቲ ሓሳባት ይሓቁፍ።\n\n"
                    f"#### 2. ስጉምቲ ብስጉምቲ መብርሂ\n"
                    f"- **ስጉምቲ 1**: ቀዳማይ መረዳእታን ቀመራትን ምፍላይ።\n"
                    f"- **ስጉምቲ 2**: ነቲ ሒሳባዊ ወይ ሳይንሳዊ ሕጊ ብልክዕ ምትግባር።\n\n"
                    f"#### 3. መወከሲ መወከሲታት\n"
                    f"- 📚 **ሚኒስቴር ትምህርቲ ኢትዮጵያ**: መወከሲ መጽሓፍ ክፍሊ 11-12\n"
                    f"- 🤖 **ስማርትለርን AI መተንተኒ**: ዝተረጋገጸ መልሲ"
                )
            else:
                return (
                    f"### 🎓 SmartLearn AI አስተማሪ (አማርኛ) — {model}\n\n"
                    f"የጠየቁትን ጥያቄ በጥልቀት ተመልክቼዋለሁ፡ **\"{last_message}\"**\n\n"
                    f"#### 1. ዋና ፅንሰ-ሃሳብ\n"
                    f"ይህ የትምህርት ርዕስ በኢትዮጵያ የትምህርት ሚኒስቴር ሥርዓተ-ትምህርት (MoE Curriculum) መሠረት ቁልፍ ከሆኑ ርዕሶች አንዱ ነው።\n\n"
                    f"#### 2. ደረጃ በደረጃ ማብራሪያ\n"
                    f"- **ደረጃ 1**: የተሰጡትን መረጃዎችና ተለዋዋጮች መለየት።\n"
                    f"- **ደረጃ 2**: ተገቢውን የሂሳብ ወይም የሳይንስ ቀመር ($E = mc^2$ / $f(x)$) መጠቀም።\n"
                    f"- **ደረጃ 3**: የመጨረሻውን መልስ ማረጋገጥ።\n\n"
                    f"#### 3. ማጠቃለያና መጽሐፍ ማጣቀሻ\n"
                    f"- 📚 **የትምህርት ሚኒስቴር (MoE Ethiopia)**: የክፍል 9-12 የትምህርት መመሪያ\n"
                    f"- 🔍 **የፈተና ዝግጅት**: ለአገር አቀፍ ፈተና እና የዩኒቨርሲቲ መግቢያ ዝግጅት ከፍተኛ ጠቀሜታ አለው።"
                )

        if is_afaan_oromo:
            return (
                f"### 🎓 SmartLearn AI Barsiisaa (Afaan Oromoo) — {model}\n\n"
                f"Gaaffii keessan qoradheen jira: **\"{last_message}\"**\n\n"
                f"#### 1. Qabiyyee Bu'uuraa\n"
                f"Barnoonni kun sirna barnootaa Ministeera Barnootaa Itoophiyaa (MoE) keessatti bakka guddaa qaba.\n\n"
                f"#### 2. Ibsa Sadarkaa Sadarkaadhaan\n"
                f"- **Sadarkaa 1**: Qabxiilee fi foormulaalee bu'uuraa adda baasuu.\n"
                f"- **Sadarkaa 2**: Herrega ykn saayinsii sana qorachuun hojiirra oolchuu.\n\n"
                f"#### 3. Wabii Barnootaa\n"
                f"- 📚 **Ministeera Barnootaa (MoE)**: Kitaaba Barataa Kutaa 9-12\n"
                f"- 🤖 **Gorsa AI**: Qormaata bioolessaa fi Yuunivarsiitiif qophii gahaa gochuu."
            )

        # 1. DeepSeek R1 Reasoning Persona
        if "deepseek" in model_lower or "r1" in model_lower:
            return (
                f"> 💭 **DeepSeek R1 Thinking Process (Duration: 3.4s)**\n"
                f"> - *Analyzing problem input*: \"{last_message}\"\n"
                f"> - *Evaluating Ethiopian curriculum syllabus alignment*: MoE Grade 11-12 & University Standards\n"
                f"> - *Evaluating constraint boundaries*: Verifying logical consistency and base cases...\n"
                f"> - *Step 1*: Deconstruct query into fundamental principles.\n"
                f"> - *Step 2*: Formulate mathematical/algorithmic hypothesis.\n"
                f"> - *Step 3*: Double check edge cases and proof correctness. Verified.\n\n"
                f"### 🧠 DeepSeek R1 Verified Solution\n\n"
                f"**Query**: \"{last_message}\"\n\n"
                f"**Formal Deduction**:\n"
                f"1. **Core Thesis**: Under Ethiopian curriculum axioms, this problem reduces to determining optimal invariant states.\n"
                f"2. **Step-by-step Proof / Explanation**:\n"
                f"   - Let the target state be defined as $\\mathcal{{S}}_{{target}}$.\n"
                f"   - By applying recursive partitioning: $T(n) = 2T(n/2) + \\mathcal{{O}}(n)$.\n"
                f"   - By the Master Theorem (Case 2), the asymptotic bound yields $\\Theta(n \\log n)$.\n\n"
                f"3. **Citations & Grounding**:\n"
                f"   - 📚 *MoE Grade 12 Advanced Natural Science Mathematics / CLRS Chapter 4*\n"
                f"   - 🔍 *Academic Search Grounding: Peer-reviewed algorithmic recurrence proofs*\n"
                f"   - 🤖 *DeepSeek R1 Verified Deductive Chain*"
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
                f"💡 *Tip: Check by substituting $x=5$ back into the original expression.*\n\n"
                f"- 📚 **Curriculum Match**: MoE Grade 10 Mathematics Unit 2 (Quadratic Equations)"
            )

        # 3. Google NotebookLM Source-Grounded Mode
        elif "notebook" in model_lower or "cite" in last_lower or "source" in last_lower or "pdf" in last_lower:
            return (
                f"### 📓 Google NotebookLM Grounded Study Guide\n\n"
                f"**Source Documents Analyzed**: *Ethiopian MoE Curriculum Standards*, *Introduction to Algorithms (CLRS)*, *AI Modern Approach*\n\n"
                f"#### Key Findings regarding \"{last_message}\":\n\n"
                f"- **Core Theorem** [p. 142, Chapter 6]: The data structure guarantees logarithmic time guarantees under randomized balancing.\n"
                f"- **Practical Limitation** [p. 158]: Cache locality is inferior compared to B-Trees in large-scale database disk paging.\n\n"
                f"🎙️ **Audio Overview Summary Script**:\n"
                f"> **Host A**: \"So why does this specific concept matter so much for Ethiopian university semester exams?\"\n"
                f"> **Host B**: \"Because almost every department examination tests the edge cases where balance rotations trigger!\"\n\n"
                f"**Verified Grounding Citations**:\n"
                f"1. 📚 *Ethiopian University Computer Science Curriculum (Course CS201)*\n"
                f"2. 🔍 *Digital Library Document #2 (Introduction to Algorithms)*\n"
                f"3. 🤖 *SmartLearn AI RAG Grounded Context*"
            )

        # 4. Exam / Ethiopian Curriculum Revision Mode
        elif any(k in last_lower for k in ["exam", "quiz", "test", "grade", "curriculum", "ethiopia"]):
            return (
                f"### 🎯 Ethiopian Academic Exam & Curriculum Guide ({model})\n\n"
                f"Based on your query: **'{last_message}'**, here is a targeted revision roadmap:\n\n"
                f"1. **Curriculum Alignment**: Matches Ethiopian Ministry of Education Secondary & Tertiary Guidelines.\n"
                f"2. **Core Concept Mastery**: Focus on definitions, derivations, and high-yield national examination questions.\n"
                f"3. **Active Recall & Testing**: Practice with the SmartLearn Quiz Engine to benchmark your progress.\n"
                f"4. **Spaced Repetition Schedule**: Re-test yourself in 24 hours, 72 hours, and 1 week.\n\n"
                f"- 📚 **Official Source**: Ethiopian MoE National Assessment and Examinations Agency (NEAEA) syllabus standards."
            )

        # 5. General Smart Tutor
        else:
            return (
                f"### 🎓 SmartLearn AI Tutor ({model})\n\n"
                f"I've analyzed your question: **\"{last_message}\"**.\n\n"
                f"Here is a structured explanation:\n\n"
                f"1. **Foundational Principle**: Always start by identifying the known parameters and target objectives.\n"
                f"2. **Step-by-step Derivation**: Break complex topics into modular sub-problems.\n"
                f"3. **Academic Application**: Used extensively in Ethiopian school curricula, engineering models, and university research.\n\n"
                f"**Citations**:\n"
                f"- 📚 *Ethiopian Academic Framework (MoE)*\n"
                f"- 🤖 *SmartLearn AI Multi-Model Reasoning Engine*\n\n"
                f"Feel free to ask for derivations, Amharic translations, code snippets, or practice questions!"
            )

