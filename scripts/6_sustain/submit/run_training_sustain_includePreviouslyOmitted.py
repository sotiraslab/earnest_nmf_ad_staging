
import os

import numpy as np
import pandas as pd
from pySuStaIn import ZscoreSustain
from sklearn.model_selection import StratifiedKFold

from atstaging.config import get, set_config
from atstaging.outputs import load_master, load_split

# CONFIG
set_config('main')
root_output_directory = get('output_directory')

# LOAD DATA
# For this script, it is more complicated, as it includes individuals
# that were previously omitted.  See `assign_datatsets.py` for a source
# of where some of this logic is coming from

master = load_master(filters=False, verbose=False)
df = master.sort_values(['Subject', 'TauAmyloidMeanDate']).reset_index(drop=True)
baseline_index = df.groupby('Subject')['TauAmyloidMeanDate'].idxmin()

# manually apply QC filter
qc_filter = pd.read_csv(os.path.join(root_output_directory, 'masterTables', 'FILTER_QC.csv'),
                        dtype={'Session': str})
qc_filter.columns = ['Subject', 'Session', 'PassQC']
df = df.merge(qc_filter, how='left', on=['Subject', 'Session'])
df = df[df['PassQC'].eq(True)].copy()

# apply some logic from `assign_datasets.py`
# But ignore dementia status/biomarker positivity
has_demographics = (~df['Age'].isna()) & (~df['SexMale'].isna())
is_baseline = df.index.isin(baseline_index)
has_training_tracers = df['TracerAmyloid'].eq('FBP') & df['TracerTau'].eq('FTP')

# look for changes to tracer
baseline_tracers = df.loc[is_baseline, ['Subject', 'TracerAmyloid', 'TracerTau']]
baseline_tracers.columns = ['Subject', 'BaselineTracerAmyloid', 'BaselineTracerTau']
tracer_tracker = df[['Subject', 'Session', 'TracerAmyloid', 'TracerTau']]
tracer_tracker = tracer_tracker.merge(baseline_tracers, how='left', on='Subject')
followup_tracer_changes = tracer_tracker['BaselineTracerAmyloid'].ne(tracer_tracker['TracerAmyloid']) | tracer_tracker['BaselineTracerTau'].ne(tracer_tracker['TracerTau'])

# load validation data to make sure there is no overlap
validation = load_split(split='validation', longitudinal='baseline', verbose=False)

# select the final pool of subjects
indata = df.loc[
    is_baseline &
    has_training_tracers &
    has_demographics
    ]

# CHANGE OCCURS HERE: controls are not omitted
# control_mask = df['ControlForStaging']
# df = df[~control_mask].copy()
# biomarker_labels = list(df.columns[df.columns.str.contains('WScore')])
# sustain_data = df[biomarker_labels].copy().to_numpy()
# n_biomarkers = len(biomarker_labels)

# # PARAMETERS

# # z-score stuff
# Z_vals = np.zeros((n_biomarkers, 1))
# Z_vals[:] = 2.5
# Z_max = np.zeros(n_biomarkers)
# Z_max[:] = 5

# # other parameters
# N_startpoints = 25
# N_S_max = 7 # Also here, running less subtypes for now
# N_iterations_MCMC = int(1e5)

# # i/o
# output_folder = os.path.join(root_output_directory, 'sustain', 'training_wholeSample')
# os.makedirs(output_folder, exist_ok=True)
# dataset_name = 'atstaging'

# # random state
# seed = 42

# # Establish model
# sustain = ZscoreSustain(
#     data=sustain_data,
#     Z_vals=Z_vals,
#     Z_max=Z_max,
#     biomarker_labels=biomarker_labels,
#     N_startpoints=N_startpoints,
#     N_S_max=N_S_max,
#     N_iterations_MCMC=N_iterations_MCMC,
#     output_folder=output_folder,
#     dataset_name=dataset_name,
#     use_parallel_startpoints=False,
#     seed=seed
#     )

# manager = SustainManager(sustain)

# # Establish CV
# N_folds = 10
# labels = df['CDRBinned'].isin(['0.5', '1.0+']).astype(float).values
# cv = StratifiedKFold(n_splits=N_folds, shuffle=True)
# cv_it = cv.split(sustain_data, labels)

# test_indices = []
# for train, test in cv_it:
#     test_indices.append(test)
# test_indices = np.array(test_indices, dtype='object')

# # RUN
# manager.run_main(slurm=False)
# # manager.run_cv(test_indices)