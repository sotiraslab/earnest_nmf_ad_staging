import shutil
import subprocess

def execute(cmd, shell=False, verbose=True, env=None, wsl=False):
    if not wsl:
        popen = subprocess.Popen(cmd,
                                stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT,
                                universal_newlines=True,
                                shell=shell,
                                env=env)
        while True:
            line = popen.stdout.readline()
            if not line:
                break
            if verbose:
                print(line.strip())
        popen.stdout.close()
        return_code = popen.wait()
        if return_code:
            raise subprocess.CalledProcessError(return_code, cmd)
    else:
        execute_from_wsl(*cmd)
    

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