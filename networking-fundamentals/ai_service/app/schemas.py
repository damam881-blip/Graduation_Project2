from __future__ import annotations

from typing import Literal
from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class SourceReference(BaseModel):
    model_config = ConfigDict(extra="ignore", populate_by_name=True)

    source_id: str = Field(alias="sourceId", min_length=1, max_length=160)
    title: str = Field(min_length=1, max_length=500)
    url: str = Field(min_length=1, max_length=2000)
    relevant_sections: str = Field(default="", alias="relevantSections", max_length=2000)
    review_status: str = Field(alias="reviewStatus", min_length=1, max_length=120)

    @field_validator("review_status")
    @classmethod
    def verified_source_only(cls, value: str) -> str:
        if not value.lower().startswith("verified"):
            raise ValueError("Only verified source references may be sent to generation")
        return value


class EvidenceChunk(BaseModel):
    model_config = ConfigDict(extra="ignore", populate_by_name=True)

    chunk_id: str = Field(alias="chunkId", min_length=1, max_length=240)
    unit_id: str = Field(alias="unitId", min_length=1, max_length=120)
    section_id: str = Field(alias="sectionId", min_length=1, max_length=160)
    language: Literal["en", "ar"]
    release_id: str = Field(alias="releaseId", min_length=1, max_length=160)
    approval_status: Literal["approved"] = Field(alias="approvalStatus")
    heading: str = Field(min_length=1, max_length=500)
    body: str = Field(min_length=1, max_length=12000)
    source_refs: list[SourceReference] = Field(alias="sourceRefs", min_length=1, max_length=20)


class GenerateDraftRequest(BaseModel):
    """Private generation request. UI tutor labels are deliberately not represented."""

    model_config = ConfigDict(extra="forbid", populate_by_name=True)

    language: Literal["en", "ar"]
    question: str = Field(min_length=1, max_length=4000)
    content_version: str = Field(alias="contentVersion", min_length=1, max_length=80)
    knowledge_base_release_id: str = Field(
        alias="knowledgeBaseReleaseId", min_length=1, max_length=160
    )
    # Optional learning context. It can be used as a ranking/relevance hint only.
    course_id: str | None = Field(default=None, alias="courseId", max_length=120)
    lesson_id: str | None = Field(default=None, alias="lessonId", max_length=120)
    evidence: list[EvidenceChunk] = Field(min_length=1, max_length=5)

    @field_validator("question")
    @classmethod
    def non_blank_question(cls, value: str) -> str:
        if not value.strip():
            raise ValueError("question cannot be blank")
        return value.strip()

    @model_validator(mode="after")
    def validate_context_and_evidence(self) -> "GenerateDraftRequest":
        if self.lesson_id and not self.course_id:
            raise ValueError("courseId is required when lessonId is provided")
        if any(item.language != self.language for item in self.evidence):
            raise ValueError("Evidence language must match request language")
        return self


class TokenUsage(BaseModel):
    prompt_tokens: int | None = Field(default=None, alias="promptTokens", ge=0)
    completion_tokens: int | None = Field(default=None, alias="completionTokens", ge=0)
    total_tokens: int | None = Field(default=None, alias="totalTokens", ge=0)


class GenerateDraftResponse(BaseModel):
    """Internal draft only; it is not a validated student-facing answer."""

    draft_answer: str = Field(alias="draftAnswer", min_length=1)
    language: Literal["en", "ar"]
    content_version: str = Field(alias="contentVersion")
    knowledge_base_release_id: str = Field(alias="knowledgeBaseReleaseId")
    model: str
    finish_reason: str | None = Field(default=None, alias="finishReason")
    usage: TokenUsage | None = None
    finalization_required: Literal[True] = Field(
        default=True, alias="finalizationRequired"
    )
    grounding_status: Literal["not_validated"] = Field(
        default="not_validated", alias="groundingStatus"
    )
