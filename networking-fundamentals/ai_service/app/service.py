from __future__ import annotations

from app.providers.base import ModelProvider, ModelResult
from app.schemas import GenerateDraftRequest


def build_messages(request: GenerateDraftRequest) -> list[dict[str, str]]:
    """Conservative N5-03 baseline prompt; N5-04 will own the reviewed prompt policy."""
    if request.language == "ar":
        system = (
            "أنت مساعد تعليمي لموضوعات شبكات الحاسوب. استخدم الأدلة المعطاة فقط. "
            "لا تضف حقائق أو أرقامًا أو مراجع غير موجودة في الأدلة. إذا لم تكفِ الأدلة "
            "لتغطية السؤال، صرّح بوضوح أن المعلومات المتاحة غير كافية. أجب بالعربية، "
            "مع الإبقاء على أسماء البروتوكولات والمصطلحات التقنية القياسية كما هي عند الحاجة."
        )
        evidence_label = "الأدلة المعتمدة"
        question_label = "سؤال الطالب"
    else:
        system = (
            "You are an educational assistant for computer networking. Use only the supplied "
            "evidence. Do not add facts, numbers, or references that are absent from the evidence. "
            "If the evidence does not cover the question, clearly say the available information "
            "is insufficient. Answer in English."
        )
        evidence_label = "Approved evidence"
        question_label = "Student question"

    blocks: list[str] = []
    for item in request.evidence:
        blocks.append(
            f"[chunkId={item.chunk_id}; unitId={item.unit_id}; sectionId={item.section_id}]\n"
            f"Heading: {item.heading}\n{item.body}"
        )
    user = (
        f"{evidence_label}:\n\n" + "\n\n---\n\n".join(blocks)
        + f"\n\n{question_label}:\n{request.question}"
    )
    return [{"role": "system", "content": system}, {"role": "user", "content": user}]


async def generate_draft(provider: ModelProvider, request: GenerateDraftRequest,
                         *, max_tokens: int, temperature: float) -> ModelResult:
    return await provider.generate(
        build_messages(request), max_tokens=max_tokens, temperature=temperature
    )
