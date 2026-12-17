#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Created on Tue Dec 15 17:01:22 2026

@author: earnestt1234
"""

import os

import pandas as pd

from atstaging.dataorg import a4, adni, gs1, gs2, oasis, scan
from atstaging.config import get, set_config
from atstaging.outputs import setup_outputs_folder, load_master
from atstaging.dataorg.utils import load_loni_downloads_with_caching, report_download_coverage

# SETUP
set_config('main')
OUTPUT_FOLDER = get('output_directory')
setup_outputs_folder(OUTPUT_FOLDER)
BASEDATE = pd.Timestamp(year=2001, month=1, day=1)

PREPROC_OUTPUT_DIR = r"E:\atproc_extra_processing\preprocessed"

#%% A4

A4_FBP = 'E:/atproc_extra_processing/raw_downloads/A4/FBP'
A4_FTP = 'E:/atproc_extra_processing/raw_downloads/A4/FTP'
A4_T1 = 'E:/atproc_extra_processing/raw_downloads/A4/T1'
A4_SUBJINFO = os.path.expanduser('~/Desktop/studydata/a4/Derived Data/SUBJINFO.csv')
A4_PET_VA = os.path.expanduser('~/Desktop/studydata/a4/External Data/imaging_PET_VA.csv')
A4_CDR = os.path.expanduser('~/Desktop/studydata/a4/Raw Data/cdr.csv')

# MAIN
a4_proctable = a4.create_preproc_table(
    fbp_directory=A4_FBP,
    ftp_directory=A4_FTP,
    t1_directory=A4_T1,
    basedate=BASEDATE
)
a4_proctable.insert(0, 'DataSet', 'A4')
a4_features = a4.create_feature_table(
    preproc=a4_proctable,
    path_a4_subjinfo=A4_SUBJINFO,
    path_a4_petva=A4_PET_VA,
    path_a4_cdr=A4_CDR,
    basedate=BASEDATE,
    apply_filters=False
)

#%% ADNI

# INPUTS (see docstring above)
SELECTED_AMYLOID_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/adni_selected_amyloid_search.csv')
SELECTED_TAU_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/adni_selected_tau_search.csv')
SELECTED_T1_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/adni_selected_t1_search.csv')
DOWNLAD_FOLDER = os.path.expanduser('E:/atproc_extra_processing/raw_downloads/ADNI')
TABULAR_FOLDER = os.path.expanduser('~/Desktop/studydata/adni/')
USE_CACHED = False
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
adni_features = adni.create_feature_table(adni_proctable, tabular_folder=TABULAR_FOLDER, apply_filters=False)

#%% GS1

# INPUTS (see docstring above)
PET_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/gs1_allpet_search.csv')
MRI_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/gs1_allmri_search.csv')
DOWNLAD_FOLDER = os.path.expanduser('~/Desktop/atstaging/searches/')
TABULAR_FOLDER = os.path.expanduser('~/Desktop/studydata/gs1/CSV')
USE_CACHED = False
CACHEDIR = os.path.join(OUTPUT_FOLDER, 'downloadLists')

# MAIN
downloads = load_loni_downloads_with_caching('gs1', cachedir=CACHEDIR, download_folder=DOWNLAD_FOLDER, use_cached=USE_CACHED)
subject_table = gs1.create_subject_table(pet_search=PET_SEARCH, mri_search=MRI_SEARCH)
gs1_proctable = gs1.create_preproc_table(subject_table=subject_table, download_table=downloads)
gs1_proctable.insert(0, 'DataSet', 'GS1')
gs1_features = gs1.create_feature_table(gs1_proctable, tabular_folder=TABULAR_FOLDER, apply_filters=False)

#%% GS2

# INPUTS (see docstring above)
PET_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/gs2_allpet_search.csv')
MRI_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/gs2_allmri_search.csv')
GS2_NIFTI_CSV = os.path.join(OUTPUT_FOLDER, 'downloadLists', 'gs2_nifti_images_EXTRAPROC.csv')
TABULAR_FOLDER = os.path.expanduser('~/Desktop/studydata/gs2/CSV')
CACHEDIR = os.path.join(OUTPUT_FOLDER, 'downloadLists')

# MAIN
gs2_proctable = gs2.create_preproc_table(pet_search=PET_SEARCH, mri_search=MRI_SEARCH, gs2_reorganize_images_csv=GS2_NIFTI_CSV)
gs2_proctable.insert(0, 'DataSet', 'GS2')
gs2_features = gs2.create_feature_table(gs2_proctable, tabular_folder=TABULAR_FOLDER, apply_filters=False)

#%% HABS

# Not needed: all are validation subjects (PIB/FTP)

#%% HABS-HD

# Not needed: All are validation subjects (FBB/P26)

#%% OASIS

# TODO: Currently using the CHPC copy of the OASIS conversion CSVs
# Will need to change this to fit CUBIC organization

AMY_CONVERSION_CSV = os.path.expanduser('~/Desktop/atstaging/downloadLists/oasis3_amyloid_conversion.csv')
TAU_CONVERSION_CSV = os.path.expanduser('~/Desktop/atstaging/downloadLists/oasis3_tau_conversion.csv')
MRI_CONVERSION_CSV = os.path.expanduser('~/Desktop/atstaging/downloadLists/oasis3_mri_conversion.csv')
OASIS3_DEMOGRAPHICS = os.path.expanduser('~/Desktop/studydata/oasis/OASIS3_data_files/scans/demo-demographics/resources/csv/files/OASIS3_demographics.csv')
OASIS3_CDR = os.path.expanduser('~/Desktop/studydata/oasis/OASIS3_data_files/scans/UDSb4-Form_B4__Global_Staging__CDR__Standard_and_Supplemental/resources/csv/files/OASIS3_UDSb4_cdr.csv')
OASIS3_CENTILOID = os.path.expanduser('~/Desktop/studydata/oasis/OASIS3_data_files/scans/Centiloid-Amyloid_Centiloid_Values/resources/csv/files/OASIS3_amyloid_centiloid.csv')
BASEDATE = pd.Timestamp(year=2001, month=1, day=1)

# MAIN
oasis_proctable = oasis.create_preproc_table(AMY_CONVERSION_CSV, TAU_CONVERSION_CSV, MRI_CONVERSION_CSV, basedate=BASEDATE)
oasis_features = oasis.create_feature_table(
    preproc_table=oasis_proctable,
    oasis3_demographics=OASIS3_DEMOGRAPHICS,
    oasis3_cdr=OASIS3_CDR,
    oasis3_centiloid=OASIS3_CENTILOID,
    basedate=BASEDATE,
    apply_filters=False)
oasis_features.insert(0, 'DataSet', 'OASIS')

#%% SCAN

PET_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/scan_original_pet.csv')
MRI_SEARCH = os.path.expanduser('~/Desktop/atstaging/searches/scan_mri_manualEdit.csv')
DOWNLAD_FOLDER = os.path.expanduser('E:/atproc_extra_processing/raw_downloads/SCAN')
NACC_DATASET = os.path.expanduser('~/Desktop/studydata/scan/investigator_nacc74_atsubset.csv')
USE_CACHED = False
CACHEDIR = os.path.join(OUTPUT_FOLDER, 'downloadLists')

# SETUP
nacc_uds = pd.read_csv(NACC_DATASET)

# MAIN
# preprocessing table
downloads = load_loni_downloads_with_caching('scan', cachedir=CACHEDIR, download_folder=DOWNLAD_FOLDER, use_cached=USE_CACHED)
subject_table = scan.create_subject_table(PET_SEARCH, MRI_SEARCH)
scan_proctable = scan.create_preproc_table(subject_table, downloads)
scan_proctable.insert(0, 'DataSet', 'SCAN')
scan_features = scan.create_feature_table_nacc74(scan_proctable, nacc_uds=nacc_uds, apply_filters=False)


#%% FINAL: Compare to already process
potential = pd.concat([a4_features, adni_features, gs1_features, gs2_features, oasis_features, scan_features], axis=0)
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

#%% Save

# Set output directory for all scans
os.makedirs(PREPROC_OUTPUT_DIR, exist_ok=True)
unproc['OutputDirectory'] = PREPROC_OUTPUT_DIR

# Save general tables
odir = os.path.join(OUTPUT_FOLDER, 'extraProcessing')
os.makedirs(odir, exist_ok=True)

potential.to_csv(os.path.join(odir, 'potential_extra_proc_cases.csv'), index=False)
unproc.to_csv(os.path.join(odir, 'selected_extra_proc_cases.csv'), index=False)

report_download_coverage(unproc)

# Save IDs for LONI searches
id_dir = os.path.join(odir, 'loni_search_ids')
os.makedirs(id_dir, exist_ok=True)

# ADNI
adni_amy_ids = unproc.loc[unproc['DataSet'].eq('ADNI'), 'ImageIDAmyloid']
with open(os.path.join(id_dir, 'adni_amy_ids.txt'), 'w') as f:
    f.write(','.join(adni_amy_ids))

adni_tau_ids = unproc.loc[unproc['DataSet'].eq('ADNI'), 'ImageIDTau']
with open(os.path.join(id_dir, 'adni_tau_ids.txt'), 'w') as f:
    f.write(','.join(adni_tau_ids))
    
adni_t1_ids = unproc.loc[unproc['DataSet'].eq('ADNI'), 'ImageIDT1']
with open(os.path.join(id_dir, 'adni_t1_ids.txt'), 'w') as f:
    f.write(','.join(adni_t1_ids))
    
# GS2
gs2_amy_ids = unproc.loc[unproc['DataSet'].eq('GS2'), 'ImageIDAmyloid']
with open(os.path.join(id_dir, 'gs2_amy_ids.txt'), 'w') as f:
    f.write(','.join(gs2_amy_ids))

gs2_tau_ids = unproc.loc[unproc['DataSet'].eq('GS2'), 'ImageIDTau']
with open(os.path.join(id_dir, 'gs2_tau_ids.txt'), 'w') as f:
    f.write(','.join(gs2_tau_ids))
    
gs2_t1_ids = unproc.loc[unproc['DataSet'].eq('GS2'), 'ImageIDT1']
with open(os.path.join(id_dir, 'gs2_t1_ids.txt'), 'w') as f:
    f.write(','.join(gs2_t1_ids))

# SCAN
scan_amy_ids = unproc.loc[unproc['DataSet'].eq('SCAN'), 'ImageIDAmyloid']
with open(os.path.join(id_dir, 'scan_amy_ids.txt'), 'w') as f:
    f.write(','.join(scan_amy_ids))

scan_tau_ids = unproc.loc[unproc['DataSet'].eq('SCAN'), 'ImageIDTau']
with open(os.path.join(id_dir, 'scan_tau_ids.txt'), 'w') as f:
    f.write(','.join(scan_tau_ids))
    
scan_t1_ids = unproc.loc[unproc['DataSet'].eq('SCAN'), 'ImageIDT1']
with open(os.path.join(id_dir, 'scan_t1_ids.txt'), 'w') as f:
    f.write(','.join(scan_t1_ids))

# For OASIS, just look at which subjects/sessions need to be downloaded.
oasis = unproc.loc[unproc['DataSet'].eq('OASIS'),
                   ['Subject', 'Session', 'OASISSessionTau', 'OASISSessionAmyloid', 'OASISSessionT1']].copy()

# Save preproc tables
preproc_table_dir = os.path.join(odir, 'preproc_tables')
os.makedirs(preproc_table_dir, exist_ok=True)
for dataset in unproc['DataSet'].unique():
    sub = unproc[unproc['DataSet'].eq(dataset)]
    sub.to_csv(os.path.join(preproc_table_dir, f'{dataset}.csv'), index=False)
