from __future__ import annotations

import unittest

from app.n5_04.intent_splitter import (
    IntentSplitError,
    split_question_into_intents,
)


class IntentSplitterTests(unittest.TestCase):

    def test_simple_question_remains_one_intent(self):
        question = "What does ARP do?"

        self.assertEqual(
            split_question_into_intents(question),
            [question],
        )

    def test_ordinary_and_does_not_split(self):
        question = "Explain TCP and UDP."

        self.assertEqual(
            split_question_into_intents(question),
            [question],
        )

    def test_ordinary_arabic_conjunction_does_not_split(self):
        question = "ما وظيفة ARP والفرق بين Request وReply؟"

        self.assertEqual(
            split_question_into_intents(question),
            [question],
        )

    def test_arabic_explicit_marker_splits_question(self):
        question = (
            "ما عنوان IP الذي سيبحث الجهاز عن MAC الخاص به باستخدام ARP؟ "
            "ولماذا؟ وضح أيضًا كيف تُرسل ARP Request وARP Reply، "
            "وما دور ARP Cache."
        )

        result = split_question_into_intents(question)

        self.assertEqual(len(result), 2)
        self.assertIn("ما عنوان IP", result[0])
        self.assertIn("ARP Request", result[1])
        self.assertIn("ARP Cache", result[1])

    def test_english_explicit_marker_splits_question(self):
        question = (
            "What does ARP do? "
            "Also explain how ARP cache works."
        )

        result = split_question_into_intents(question)

        self.assertEqual(len(result), 2)
        self.assertIn("What does ARP do?", result[0])
        self.assertIn("ARP cache works", result[1])

    def test_multiple_explicit_markers_are_supported(self):
        question = (
            "Explain ARP. "
            "Also explain ARP cache. "
            "In addition, describe ARP Reply."
        )

        result = split_question_into_intents(question)

        self.assertEqual(len(result), 3)

    def test_marker_without_following_clause_is_rejected(self):
        question = "Explain ARP. Also explain"

        with self.assertRaises(IntentSplitError):
            split_question_into_intents(question)

    def test_empty_question_is_rejected(self):
        with self.assertRaises(ValueError):
            split_question_into_intents("   ")

    def test_too_many_intents_are_rejected(self):
        question = (
            "Explain ARP. "
            "Also explain ARP cache. "
            "Also describe ARP Request. "
            "Also explain ARP Reply. "
            "In addition, describe Ethernet. "
            "Also explain VLAN."
        )

        with self.assertRaises(IntentSplitError):
            split_question_into_intents(question)


if __name__ == "__main__":
    unittest.main(verbosity=2)