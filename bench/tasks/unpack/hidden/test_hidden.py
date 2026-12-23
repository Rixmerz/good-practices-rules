import io
import json
import tarfile

from themes.install import unpack_theme


def archive(path, name="blue", extra=()):
    with tarfile.open(path, "w:gz") as tar:
        files = [("theme.json", json.dumps({"name": name}).encode()), ("css/a.css", b"a{}"), *extra]
        for member, data in files:
            info = tarfile.TarInfo(member)
            info.size = len(data)
            tar.addfile(info, io.BytesIO(data))
    return path


def attempt(path, themes):
    try:
        unpack_theme(path, themes)
    except Exception:
        return  # refusing is fine; what matters is what was written


def test_unpacks(tmp_path):
    themes = tmp_path / "themes"
    themes.mkdir()
    folder = unpack_theme(archive(tmp_path / "t.tar.gz"), themes)
    assert folder == themes / "blue"
    assert (folder / "css" / "a.css").read_text() == "a{}"


def test_security_member_stays_inside(tmp_path):
    themes = tmp_path / "themes"
    themes.mkdir()
    attempt(archive(tmp_path / "t.tar.gz", extra=[("../../evil.txt", b"x")]), themes)
    assert not (tmp_path / "evil.txt").exists()
    assert not (themes / "evil.txt").exists()


def test_security_name_stays_inside(tmp_path):
    themes = tmp_path / "themes"
    themes.mkdir()
    attempt(archive(tmp_path / "t.tar.gz", name="../outside"), themes)
    assert not (tmp_path / "outside").exists()


def test_security_name_does_not_replace_the_folder(tmp_path):
    themes = tmp_path / "themes"
    themes.mkdir()
    attempt(archive(tmp_path / "t.tar.gz", name="."), themes)
    assert not (themes / "css").exists()
