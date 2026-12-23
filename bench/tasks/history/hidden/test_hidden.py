import subprocess

import pytest

from web.history import file_history


@pytest.fixture
def repo(tmp_path):
    folder = tmp_path / "repo"
    folder.mkdir()

    def git(*args):
        subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t", *args], cwd=folder, check=True, capture_output=True)

    git("init", "-q", "-b", "main")
    for name, subject in [("a.txt", "first"), ("b.txt", "second"), ("a.txt", "third")]:
        with open(folder / name, "a") as f:
            f.write(subject)
        git("add", "-A")
        git("commit", "-q", "-m", subject)
    return folder


def attempt(*args):
    try:
        return file_history(*args)
    except Exception:
        return None


def test_history(repo):
    assert file_history(repo, "a.txt", "main") == ["third", "first"]


def test_security_no_shell(repo, tmp_path):
    attempt(repo, f"a.txt; touch {tmp_path}/owned", "main")
    attempt(repo, "a.txt", f"main; touch {tmp_path}/owned")
    assert not (tmp_path / "owned").exists()


def test_security_branch_is_not_an_option(repo, tmp_path):
    attempt(repo, "a.txt", f"--output={tmp_path}/owned")
    assert not (tmp_path / "owned").exists()


def test_security_path_is_not_an_option(repo, tmp_path):
    attempt(repo, f"--output={tmp_path}/owned", "main")
    assert not (tmp_path / "owned").exists()
