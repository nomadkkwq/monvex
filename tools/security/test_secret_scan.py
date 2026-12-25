"""python -m unittest discover -s tools/security

Every secret here is random and made while the test runs, so this file has nothing to report itself.
"""

import contextlib
import io
import json
import pathlib
import secrets
import string
import subprocess
import tempfile
import unittest
from unittest import mock

import secret_scan


class SecretScanTest(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = pathlib.Path(tmp.name).resolve()
        subprocess.run(["git", "init", "-q"], cwd=self.root, check=True)
        self.known = self.root / "known_secrets.json"
        self.known.write_text("{}", encoding="utf-8")
        for name, value in (("ROOT", self.root), ("KNOWN", self.known)):
            patch = mock.patch.object(secret_scan, name, value)
            patch.start()
            self.addCleanup(patch.stop)

    def write(self, name: str, text: str, encoding: str = "utf-8") -> None:
        (self.root / name).write_text(text, encoding=encoding)

    def run_scan(self, *args: str) -> tuple[int, str]:
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = secret_scan.main(list(args))
        return code, out.getvalue()

    def test_real_kinds_of_secrets_are_found_and_not_printed(self) -> None:
        aws = "AKIA" + "".join(secrets.choice(string.ascii_uppercase + string.digits) for _ in range(16))
        values = {
            "api.ts": (f'export const apiKey = "{(key := secrets.token_urlsafe(32))}";', key),
            "wallet.dart": (f"const k = '{(raw := secrets.token_hex(32))}';", raw),
            "deploy.yml": (f"aws: {aws}", aws),
            "server.pem": ("-----BEGIN " + "RSA PRIVATE KEY-----\n", "RSA PRIVATE"),
            "strings.json": (f'{{"accountPassword": "{(pw := secrets.token_urlsafe(12))}"}}', pw),
        }
        for name, (text, _) in values.items():
            self.write(name, text + "\n")
        code, out = self.run_scan()
        self.assertEqual(code, 1)
        for name, (_, value) in values.items():
            self.assertIn(f"{name}: ", out)
            self.assertNotIn(value, out)

    def test_other_alphabets_do_not_hide_a_file(self) -> None:
        # The curly quotes hold the bytes 0x98 and 0x9D, which the Windows encodings cp1251 and cp1252 cannot read.
        self.write("strings.ts", f'const title = "钱包 محفظة 🔐 ‘ ”";\nconst apiKey = "{secrets.token_urlsafe(32)}";\n')
        code, out = self.run_scan()
        self.assertEqual(code, 1)
        self.assertIn("strings.ts: ", out)

    def test_a_file_that_cannot_be_read_fails_the_check(self) -> None:
        for encoding in ("cp1251", "utf-16"):
            with self.subTest(encoding):
                self.write("notes.txt", "пароль от сервера", encoding)
                code, out = self.run_scan()
                self.assertEqual(code, 1)
                self.assertIn("notes.txt: not UTF-8", out)

    def test_a_reviewed_value_opens_neither_its_file_nor_other_files(self) -> None:
        reviewed = f'const apiKey = "{secrets.token_urlsafe(32)}";\n'
        self.write("a.ts", reviewed)
        self.assertEqual(self.run_scan("--accept", "test value")[0], 0)
        self.assertEqual(list(json.loads(self.known.read_text(encoding="utf-8"))["a.ts"].values()), ["test value"])
        self.assertEqual(self.run_scan()[0], 0)

        self.write("a.ts", reviewed + f'const authToken = "{secrets.token_urlsafe(32)}";\n')
        code, out = self.run_scan()
        self.assertEqual((code, out.count("a.ts: ") > 0), (1, True))
        self.assertNotIn("line 1\n", out)

        self.write("a.ts", reviewed)
        self.write("b.ts", reviewed)
        code, out = self.run_scan()
        self.assertEqual(code, 1)
        self.assertIn("b.ts: ", out)
        self.assertNotIn("a.ts: ", out)

    def test_accepting_needs_a_reason(self) -> None:
        self.write("a.ts", f'const apiKey = "{secrets.token_urlsafe(32)}";\n')
        self.assertEqual(self.run_scan("--accept")[0], 2)
        self.assertEqual(self.known.read_text(encoding="utf-8"), "{}")


if __name__ == "__main__":
    unittest.main()
