import shutil
import subprocess

# 0 means "no special flags", which is what macOS and Linux require
CREATION_FLAGS = getattr(subprocess, "CREATE_NO_WINDOW", 0)

def execute(cmd, shell=False, verbose=True, env=None):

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

def check_wsl_command_available(command_name):
    """Return True if cmd is available in the default WSL distro."""
    if shutil.which("wsl") is None:
        return False
    result = subprocess.run(
        ["wsl", "-e", "bash", "-lic", 'command -v -- "$1"', "_", command_name],
        capture_output=True,
    )
    return result.returncode == 0

def execute_from_wsl(command, *args, **kwargs):
    """Run a command in WSL and return the CompletedProcess."""
    wsl_command = ["wsl", "-e", "bash", "-lic", " ".join(command)]
    # print(wsl_command)
    execute(wsl_command, *args, **kwargs)

def get_wsl_path(path):
    result = subprocess.run(
        ["wsl", "-e", "wslpath", "-a", str(path)],
        capture_output=True,
        encoding="utf-8",
        check=True
    )
    return result.stdout.strip()