# N5 Model Selection Status

No final local model is approved.

Previous benchmark work found Qwen3-1.7B to be the strongest English baseline among the candidates tested, but its Arabic reliability and topic coverage were not sufficient for final approval. Qwen3-0.6B was excluded as a primary candidate; other small candidates also showed accuracy or output-quality limitations.

The adapter therefore uses a provider interface and a generic local model name. It does not download weights, pin a model revision, or claim inference quality. The next model-selection action is a controlled bilingual generation pilot using fixed retrieved evidence, followed by the actual MSI CPU/RAM/latency run.
