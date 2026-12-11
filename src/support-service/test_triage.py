import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import triage


def ticket(id=1, status="open", from_support=0, count=1):
    messages = [{"from_support": from_support, "body": "Erro ao logar", "author": "Ana", "created": "x"}] * count
    return {"id": id, "status": status, "title": "T", "version": "0.9.40", "messages": messages}


def model(category="question", resolved=True, reply="Faça isto."):
    return lambda prompt: json.dumps({"category": category, "reply": reply, "resolved": resolved})


class TriageTest(unittest.TestCase):
    def test_decide_rules(self):
        self.assertEqual("resolved", triage.decide(ticket(), model())["status"])
        self.assertEqual("in_progress", triage.decide(ticket(), model("environment", True))["status"])
        self.assertEqual("in_progress", triage.decide(ticket(), model(resolved=False))["status"])
        bug = triage.decide(ticket(), model("bug", True))
        self.assertIsNone(bug["status"])  # bug nunca é fechado
        self.assertEqual("in_progress", triage.decide(ticket(), model("feature", True))["status"])
        self.assertTrue(bug["reply"].startswith(triage.MARK))

    def test_decide_rejects_bad_output(self):
        for bad in ("não é json", json.dumps({"category": "x", "reply": "a"}), json.dumps({"category": "bug"}),
                    json.dumps({"category": "bug", "reply": " "})):
            self.assertIsNone(triage.decide(ticket(), lambda prompt, bad=bad: bad))

    def test_pending(self):
        state = {"2": 1}
        found = list(triage.pending([ticket(1), ticket(2), ticket(3, "resolved"), ticket(4, from_support=1)], state))
        self.assertEqual([1], [t["id"] for t in found])
        self.assertEqual([2], [t["id"] for t in triage.pending([ticket(2, count=2)], state)])

    def test_run_posts_reply_and_notifies_on_bug(self):
        calls, notes = [], []

        def fake_http(url, data=None, headers=None, timeout=60):
            calls.append((url, data))
            return {"tickets": [ticket(7)]} if url.endswith("/agent/tickets") else {"id": 7}

        with tempfile.TemporaryDirectory() as folder, mock.patch.object(triage, "http", fake_http):
            state_file = Path(folder) / "state.json"
            triage.run(state_file, "http://x", "t", model("bug"), notes.append)
            self.assertEqual({"7": 1}, json.loads(state_file.read_text()))
            self.assertNotIn("status", calls[1][1])
            self.assertEqual(1, len(notes))
            triage.run(state_file, "http://x", "t", model("bug"), notes.append)
            self.assertEqual(3, len(calls))  # segunda rodada só lista; não responde de novo


class PromptAttachmentsTest(unittest.TestCase):
    def test_prompt_lists_attachments_so_the_model_does_not_ask_for_a_print(self):
        t = ticket()
        t["attachments"] = [{"id": 1, "name": "erro.png"}, {"id": 2, "name": "diagnostico.zip"}]
        self.assertIn("ANEXOS: erro.png, diagnostico.zip", triage.prompt_for(t))
        self.assertIn("ANEXOS: nenhum", triage.prompt_for(ticket()))


if __name__ == "__main__":
    unittest.main()
