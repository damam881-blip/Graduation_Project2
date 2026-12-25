# N5-04 Remote-Subnet ARP Next-Hop Guard

Revision: `remote-subnet-arp-next-hop-guard-v1`
Base checkpoint: `N5-04_MULTI_INTENT_DEV_79_TESTS_20261225.zip`

## Files included

- `app/providers/llama_cpp.py`
  - Sends `chat_template_kwargs: {"enable_thinking": false}` for local Qwen3 generation.
- `app/n5_04/prompts.py`
  - Clarifies that ARP resolves the next-hop interface MAC, not a remote destination MAC.
  - Requires citing every evidence chunk used when a claim combines routing and ARP behavior.
- `app/n5_04/finalizer.py`
  - Recognizes only explicitly labelled host, subnet mask, destination, and default-gateway IPv4 values.
  - Uses Python's `ipaddress` implementation to verify that the gateway is on the host's local subnet and the destination is remote.
  - Permits only the explicitly supplied remote destination and verified next-hop IPv4 values to appear in claims, and only when the selected evidence itself contains both the ARP and next-hop rules.
  - Rejects a claim that explicitly assigns the remote destination's MAC to ARP, and abstains if the expected next-hop address is not stated.
  - Does not weaken source verification, chunk linkage, lexical checks, the evidence gate, or student-facing restrictions.
- `tests/test_n5_04.py`
  - Adds Arabic and English positive scenario tests, wrong-target rejection, missing-next-hop rejection, prompt coverage, and a test proving question IPs are not generally whitelisted.
- `tests/test_n5_04_integration.py`
  - Updates the fake provider so the multi-intent integration test cites both evidence chunks for a claim combining routing next-hop and ARP behavior.
- `PATCH_MANIFEST.json` and `SHA256SUMS.txt`
  - Updated revision metadata, expected test count, and checksums.

## Validation performed

- `python -m unittest discover -s tests -v`: **85 tests passed**.
- `python validate_preview_patch.py`: PASS; 40 SHA-256 entries verified.
- Frozen KB release validator: PASS; approved release `N5-KB-BATCH-01-1.0.0` unchanged.
- `python -m compileall -q app tests`: PASS.
- Fake-provider multi-intent simulation: `heuristic_checks_passed`, two claims, both selected evidence chunks covered; `studentFacingEligible=False`; `semanticEntailment=not_performed`.

## Important limitation

This package has not yet passed a real-Qwen3 acceptance rerun with the new prompt and scenario guard. Run that test in the Codespaces environment after applying the patch. A heuristic pass is not semantic-entailment proof and does not approve student-facing use.

## Apply

From the project root, first back up the five code/test files listed above, then extract this patch ZIP into the project root and allow the files to overwrite. Run the full tests and `python validate_preview_patch.py` before restarting the API. Keep the model server on loopback and keep student-facing eligibility disabled.
