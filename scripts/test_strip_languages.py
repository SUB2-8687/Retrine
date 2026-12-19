from __future__ import annotations

import hashlib
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest
import zipfile

SCRIPT = Path(__file__).resolve().parent / "strip-languages.sh"
OTHERS = ["es", "vi", "ru", "fr", "zh-Hans", "pt-BR", "de", "ja"]


def run(*args, check=True):
    return subprocess.run(["bash", str(SCRIPT), *map(str, args)], capture_output=True, text=True, check=check)


def make_lproj(parent: Path, name: str):
    (parent / f"{name}.lproj").mkdir(parents=True, exist_ok=True)
    (parent / f"{name}.lproj" / "Localizable.strings").write_text('"a" = "b";\n', encoding="utf-8")


def make_app(root: Path, *, fmt=plistlib.FMT_BINARY) -> Path:
    app = root / "Spotify.app"
    app.mkdir()
    info = {"CFBundleIdentifier": "com.spotify.client",
            "CFBundleLocalizations": ["en", "ko", "es", "vi", "ru", "zh-Hans", "pt-BR"]}
    (app / "Info.plist").write_bytes(plistlib.dumps(info, fmt=fmt))
    # Spotify's own: the app, a framework and its widget extension
    for language in ["Base", "en", "ko", "en-GB", "ko-KR", *OTHERS]:
        make_lproj(app, language)
    for language in ["en", "es", "ru"]:
        make_lproj(app / "Frameworks" / "SpotifyShared.framework", language)
    for language in ["en", "es", "ja"]:
        make_lproj(app / "PlugIns" / "WidgetExtension.appex", language)
    # Retrine's own
    for language in ["en", "ko", "es", "vi", "ru"]:
        make_lproj(app / "Frameworks" / "Retrine.bundle", language)
    for language in ["en", "es", "ru"]:
        make_lproj(app / "PlugIns" / "OpenInRetrine.appex", language)
    safari = app / "PlugIns" / "OpenInRetrineSafari.appex" / "Resources"
    for language in ["es", "ko", "ru", "vi"]:
        make_lproj(safari, language)
    for language in ["en", "es", "ko", "pt_BR", "ru", "vi"]:
        (safari / "_locales" / language).mkdir(parents=True)
        (safari / "_locales" / language / "messages.json").write_text("{}", encoding="utf-8")
    # an extension of Retrine's that only ever shipped one other language keeps it
    make_lproj(app / "PlugIns" / "SpotifyGlassLiveActivity.appex", "fr")
    return app


def names(parent: Path, pattern="*.lproj"):
    return sorted(p.name for p in parent.glob(pattern))


def spotify_snapshot(app: Path):
    """Everything of Spotify's: its language folders with their files, and the app's Info.plist, byte for byte."""
    spotify = [app / "Info.plist"]
    for folder in (app, app / "Frameworks" / "SpotifyShared.framework", app / "PlugIns" / "WidgetExtension.appex"):
        spotify += [p for p in sorted(folder.glob("*.lproj/**/*")) if p.is_file()]
    return {str(p.relative_to(app)): hashlib.sha256(p.read_bytes()).hexdigest() for p in spotify}


class StripLanguagesTests(unittest.TestCase):
    def test_removes_every_language_but_english_and_korean_from_retrine(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = make_app(Path(tmp))
            result = run(app)
            self.assertEqual(names(app / "Frameworks" / "Retrine.bundle"), ["en.lproj", "ko.lproj"])
            self.assertEqual(names(app / "PlugIns" / "OpenInRetrine.appex"), ["en.lproj"])
            safari = app / "PlugIns" / "OpenInRetrineSafari.appex" / "Resources"
            self.assertEqual(names(safari), ["ko.lproj"])
            self.assertEqual(names(safari / "_locales", "*"), ["en", "ko"])
            self.assertIn("done", result.stdout)

    def test_does_not_touch_spotify(self):
        for fmt in (plistlib.FMT_BINARY, plistlib.FMT_XML):
            with self.subTest(fmt=fmt), tempfile.TemporaryDirectory() as tmp:
                app = make_app(Path(tmp), fmt=fmt)
                before = spotify_snapshot(app)
                folders = names(app) + names(app / "Frameworks" / "SpotifyShared.framework") \
                    + names(app / "PlugIns" / "WidgetExtension.appex")
                run(app)
                self.assertEqual(spotify_snapshot(app), before)
                self.assertEqual(folders, names(app) + names(app / "Frameworks" / "SpotifyShared.framework")
                                 + names(app / "PlugIns" / "WidgetExtension.appex"))
                for language in OTHERS:
                    self.assertTrue((app / f"{language}.lproj").is_dir())
                self.assertEqual(plistlib.loads((app / "Info.plist").read_bytes())["CFBundleLocalizations"],
                                 ["en", "ko", "es", "vi", "ru", "zh-Hans", "pt-BR"])

    def test_keeps_the_only_language_of_a_retrine_folder_that_has_no_english_or_korean(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = make_app(Path(tmp))
            run(app)
            self.assertEqual(names(app / "PlugIns" / "SpotifyGlassLiveActivity.appex"), ["fr.lproj"])
            self.assertEqual(run("--check", app).returncode, 0)

    def test_keeps_files_inside_the_kept_languages(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = make_app(Path(tmp))
            run(app)
            bundle = app / "Frameworks" / "Retrine.bundle"
            self.assertTrue((bundle / "ko.lproj" / "Localizable.strings").is_file())
            safari = app / "PlugIns" / "OpenInRetrineSafari.appex" / "Resources" / "_locales"
            self.assertTrue((safari / "en" / "messages.json").is_file())

    def test_running_it_again_changes_nothing(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = make_app(Path(tmp))
            run(app)
            self.assertIn("no other Retrine language packs", run(app).stdout)

    def test_check_fails_while_other_languages_are_left_and_passes_after(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = make_app(Path(tmp))
            failed = run("--check", app, check=False)
            self.assertNotEqual(failed.returncode, 0)
            self.assertIn("still has other Retrine languages", failed.stderr)
            run(app)
            self.assertEqual(run("--check", app).returncode, 0)

    def test_check_ignores_spotifys_own_languages(self):
        with tempfile.TemporaryDirectory() as tmp:
            app = Path(tmp) / "Spotify.app"
            app.mkdir()
            (app / "Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": "x"}))
            for language in ["en", "ko", *OTHERS]:
                make_lproj(app, language)
            self.assertEqual(run("--check", app).returncode, 0)

    def test_check_reads_an_ipa(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            app = make_app(root)

            def package(name: str) -> Path:
                ipa = root / name
                with zipfile.ZipFile(ipa, "w") as archive:
                    for path in sorted(app.rglob("*")):
                        archive.write(path, f"Payload/{app.name}/{path.relative_to(app)}")
                return ipa

            failed = run("--check", package("before.ipa"), check=False)
            self.assertNotEqual(failed.returncode, 0)
            self.assertIn("_locales", failed.stdout)
            run(app)
            # Spotify's other languages are still in the IPA, and it passes
            self.assertEqual(run("--check", package("after.ipa")).returncode, 0)

    def test_rejects_a_folder_that_is_not_an_app(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertNotEqual(run(tmp, check=False).returncode, 0)


if __name__ == "__main__":
    unittest.main()
