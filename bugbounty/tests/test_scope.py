import datetime, importlib.util, json, pathlib, tempfile, unittest
from unittest import mock
A = pathlib.Path(__file__).resolve().parent.parent
sp = importlib.util.spec_from_file_location("recon_bb", A / "recon-bb.py"); R = importlib.util.module_from_spec(sp); sp.loader.exec_module(R)
HARI = datetime.date(2026, 12, 23)


class Scope(unittest.TestCase):
    def setUp(self):
        self.d = pathlib.Path(tempfile.mkdtemp())
        p = mock.patch.object(R, "SCOPE_DIR", self.d); p.start(); self.addCleanup(p.stop)
        (self.d / "uji.json").write_text(json.dumps({"host": ["api.contoh.com", "8.8.4.4", "10.0.0.5", "0.0.0.0/1"], "berlaku_sampai": "2026-12-31"}))
        (self.d / "basi.json").write_text(json.dumps({"host": ["api.contoh.com"], "berlaku_sampai": "2026-11-30"}))

    def tolak(self, entri, program="uji"):
        with self.assertRaises(R.Ditolak):
            R.periksa_scope(entri, program, HARI)

    def test_diterima(self):
        self.assertEqual(R.periksa_scope([" API.contoh.com. ", "8.8.4.4"], "uji", HARI), ["api.contoh.com", "8.8.4.4"])
        self.assertEqual(R.periksa_scope(["10.202.0.2"], "", HARI), ["10.202.0.2"])

    def test_ditolak(self):
        for e in ("128.0.0.0/1", "0.0.0.0/1", "0.0.0.0", "10.0.0.5", "192.168.1.1", "127.0.0.1", "169.254.169.254", "*.contoh.com",
                  "lain.contoh.com", "contoh.com", "localhost", "::1", "-j", "a b.com", "$(id).com", "1.1.1.1", "8.8.4.4 9.9.9.9", "2130706433"):
            with self.subTest(e):
                self.tolak([e])
        self.tolak([]); self.tolak(["api.contoh.com", "1.1.1.1"])

    def test_program(self):
        self.tolak(["api.contoh.com"], ""); self.tolak(["api.contoh.com"], "tidakada"); self.tolak(["api.contoh.com"], "basi"); self.tolak(["api.contoh.com"], "../uji")


if __name__ == "__main__":
    unittest.main()
