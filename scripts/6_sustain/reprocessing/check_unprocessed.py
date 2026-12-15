#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Created on Tue Dec 15 17:01:22 2026

@author: earnestt1234
"""

import os

import pandas as pd

from atstaging.dataorg import a4, adni
from atstaging.config import get, set_config
from atstaging.outputs import setup_outputs_folder, load_master
from atstaging.dataorg.utils import load_loni_downloads_with_caching

# SETUP
set_config('main')
OUTPUT_FOLDER = get('output_directory')
setup_outputs_folder(OUTPUT_FOLDER)

#%% ADNI

# INPUTS (see docstring above)
SELECTED_AMYLOID_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/adni_selected_amyloid_search.csv')
SELECTED_TAU_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/adni_selected_tau_search.csv')
SELECTED_T1_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/adni_selected_t1_search.csv')
DOWNLAD_FOLDER = os.path.expanduser('~/Desktop/atstaging/searches/')
TABULAR_FOLDER = os.path.expanduser('~/Desktop/studydata/adni/')
USE_CACHED = False
# SETUP
set_config('main')
OUTPUT_FOLDER = get('output_directory')
setup_outputs_folder(OUTPUT_FOLDER)
CACHEDIR = os.path.join(OUTPUT_FOLDER, 'downloadLists')

# # MAIN
setup_outputs_folder(OUTPUT_FOLDER)
downloads = load_loni_downloads_with_caching('adni', cachedir=CACHEDIR, download_folder=DOWNLAD_FOLDER, use_cached=USE_CACHED)
subject_table = adni.create_subject_table(
    selected_amyloid_search=SELECTED_AMYLOID_SEARCH,
    selected_tau_search=SELECTED_TAU_SEARCH,
    selected_t1_search=SELECTED_T1_SEARCH)
adni_proctable = adni.create_preproc_table(subject_table=subject_table, download_table=downloads)
adni_proctable.insert(0, 'DataSet', 'ADNI')
features = adni.create_feature_table(adni_proctable, tabular_folder=TABULAR_FOLDER, apply_filters=False)


#%% FINAL: Compare to already process
potential = pd.concat([features], axis=0)
potential['Subject'] = potential['Subject'].str.replace('_', '')
potential['Session'] = pd.to_datetime(potential['TauAmyloidMeanDate']).dt.strftime('%Y%m%d')
potential['SubjectSession'] = potential['Subject'] + '-' + potential['Session']
 
master = load_master(verbose=False, filters=False)
master['SubjectSession'] = master['Subject'] + '-' + master['Session']

# report unprocessed
unproc = potential[
    ~potential['SubjectSession'].isin(master['SubjectSession']) &
    ~potential['Subject'].isin(master['Subject']) &
    potential['TracerTau'].eq('FTP') &
    potential['TracerAmyloid'].eq('FBP')
    ]
