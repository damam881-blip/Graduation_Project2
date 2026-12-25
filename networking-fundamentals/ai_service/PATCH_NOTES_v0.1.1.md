# N5-04 ARP Scenario Prompt Hints v2

## Scope

This targeted patch updates only:
- `app/n5_04/prompts.py`
- `tests/test_n5_04.py`
- `PATCH_MANIFEST.json`
- `SHA256SUMS.txt`

## Behavior

When (and only when) the request includes an explicitly labelled remote-subnet example, and both the approved `remote-subnet` and `request-reply-cache` evidence sections are present, the prompt now supplies the validated scenario roles and exact required evidence chunk IDs to the model. It instructs the model to state the calculated next-hop ARP target explicitly, preserve the remote destination as the IP packet destination, and cite both evidence sections for the combined claim. ARP Request/Reply/Cache claims are directed to cite the ARP mechanism section. No evidence gate or finalizer acceptance rule is relaxed.

## Verification

- `python -m unittest discover -s tests -v`: 87 tests passed.
- `python validate_preview_patch.py`: PASS (41 SHA-256 entries).
- Frozen KB validator: PASS.
- `python -m compileall -q app tests`: PASS.

Real Qwen3 acceptance remains pending. Passing unit and prompt tests does not guarantee the live model will follow the instruction.

Student-facing eligibility remains false. Semantic entailment remains `not_performed`. The preview endpoint remains development-only.
