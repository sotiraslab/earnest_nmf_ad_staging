import shutil
import subprocess

# 0 means "no special flags", which is what macOS and Linux require
CREATION_FLAGS = getattr(subprocess, "CREATE_NO_WINDOW", 0)

def execute(cmd, shell=False, verbose=True, env=None, wsl=False):
    if wsl:
        execute_from_wsl(*cmd)
        return

    with subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        errors="replace",   # don't crash on odd bytes in tool output
        shell=shell,
        env=env,
        creationflags=CREATION_FLAGS,
    ) as popen:
        for line in popen.stdout:
            if verbose:
                print(line.rstrip(), flush=True)

    if popen.returncode:
        raise subprocess.CalledProcessError(popen.returncode, cmd)
    

def get_cli_path(command):
    return shutil.which(command)

def check_wsl_command_available(command):
    """Return True if cmd is available in the default WSL distro."""
    if shutil.which("wsl") is None:
        return False
    result = subprocess.run(
        ["wsl", "-e", "bash", "-lic", 'command -v -- "$1"', "_", command],
        capture_output=True,
    )
    return result.returncode == 0

def execute_from_wsl(*args):
    """Run a command in WSL and return the CompletedProcess."""
    return subprocess.run(
        ["wsl", "-e", "bash", "-lic", '"$@"', "_", *args],
        capture_output=True,
        encoding="utf-8",
        errors="replace",
    )