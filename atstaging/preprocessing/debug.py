#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Created on Fri Sep  6 15:48:46 2024

@author: earnestt1234
"""

from importlib.util import find_spec
import subprocess

from colorama import Fore, Style

from atstaging.config import get
from atstaging.preprocessing.execute import get_cli_path, check_wsl_command_available

def _run(command):
    return subprocess.run(
        command,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT
        )

def _check_command_returns(command):
    if isinstance(command, str):
        command = [command]
    process = _run(command)
    return process.returncode == 0, process

def check_afni(wsl=False):
    if wsl:
        runnable = check_wsl_command_available('afni')
        return runnable, 'Checked for WSL access with `atstaging.preprocessing.execute.check_wsl_command_available()`'
    else:
        path = get_cli_path('afni')
        return path is not None, 'Checked for path with `atstaging.preprocessing.execute.get_cli_path()`'

def check_ants():
    path = get_cli_path('antsRegistration')
    return path is not None, 'Checked for path with `atstaging.preprocessing.execute.get_cli_path()`'

def check_c3d():
    path = get_cli_path('c3d_affine_tool')
    return path is not None, 'Checked for path with `atstaging.preprocessing.execute.get_cli_path()`'

def check_conda():
    path = get_cli_path('conda')
    return path is not None, 'Checked for path with `atstaging.preprocessing.execute.get_cli_path()`'

def check_dcm2niix():
    path = get_cli_path('dcm2niix')
    return path is not None, 'Checked for path with `atstaging.preprocessing.execute.get_cli_path()`'

def check_deepmrseg():
    env = get('deepmrseg_env')
    conda_path = get_cli_path('conda')
    process = _run(
        [conda_path,
         'run',
         '--name', env,
         'which',
         'deepmrseg_apply'])
    return process.returncode == 0, process

def check_fsl(wsl=False):
    if wsl:
        runnable = check_wsl_command_available('fsl')
        return runnable, 'Checked for WSL access with `atstaging.preprocessing.execute.check_wsl_command_available()`'
    else:
        path = get_cli_path('fsl')
        return path is not None, 'Checked for path with `atstaging.preprocessing.execute.get_cli_path()`'

def check_packages():

    missing = []
    for pkg in ['colorama', 'nibabel', 'nifti_overlay', 'numpy']:
        spec = find_spec(pkg)
        if not spec:
            missing.append(pkg)

    if missing:
        return False, f'Missing required package(s): {missing}'
    else:
        return True, None

def run_dependency_check(wsl=False):

    print()
    print(Fore.CYAN + '-' * 25 + Style.RESET_ALL)
    print(Fore.CYAN + Style.BRIGHT + 'RUNNING DEPENDENCY CHECK' + Style.RESET_ALL)

    checks = {
        'Conda': check_conda,
        'Python packages': check_packages,
        'AFNI': check_afni,
        'ANTS Registration': check_ants,
        'FSL': check_fsl,
        'C3D': check_c3d,
        'DeepMRSeg': check_deepmrseg,
        'dcm2niix': check_dcm2niix
        }

    USE_WSL_IF_PRESENT = ['AFNI', 'FSL']

    count = 0
    total = len(checks)
    at_least_one_failure = False
    print()
    for name, func in checks.items():
        if name in USE_WSL_IF_PRESENT and wsl:
            success, metadata = func(wsl=True)
        else:
            success, metadata = func()
        response = (Fore.GREEN + 'success' + Style.RESET_ALL if success else
                    Fore.RED + 'failed' + Style.RESET_ALL)
        print(f'* {name}: ({response})')
        if not success:
            print(f'    > {metadata}')
            at_least_one_failure = True

        count += success
    color = Fore.GREEN if count == total else Fore.RED
    print(color + str(count) + Style.RESET_ALL + ' / ' + str(total) + ' passed')
    print(Fore.CYAN + '-' * 25 + Style.RESET_ALL)

    if at_least_one_failure:
        raise ValueError('Dependency check failed (see above).')


