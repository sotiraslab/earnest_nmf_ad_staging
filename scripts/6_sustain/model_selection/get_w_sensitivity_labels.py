import os

import numpy as np
import pandas as pd

from atstaging.config import get, set_config
from atstaging.outputs import load_split
from atstaging.sustain import SustainManager

set_config('main')
root_output = get('output_directory')

# load data
master = load_split(None, None, verbose=False)
wdata = master[master.columns[master.columns.str.contains('WScore')]].copy().to_numpy()

# load sustain
wrange = np.arange(1.5, 3.6, step=0.1)
model_names = [f'training_w{str(round(w, 1))}' for w in np.arange(1.5, 3.6, step=0.1)]
model_names = ['training' if name == 'training_w2.5' else name for name in model_names]

data = []
for name in model_names:
    print(name)
    sustain = SustainManager(os.path.join(root_output, 'sustain', name))
    sustain.update_output_folder(os.path.join(root_output, 'sustain', name))
    predictions = sustain.predict(wdata, n_subtypes=3, prefix=f'{name}_')
    keep = predictions[[f'{name}_MLSubtype', f'{name}_MLStage', f'{name}_SubtypeValid']].copy()
    data.append(keep)

#%%

subses = master['Subject', 'Stage']
final = pd.concat([subses] + data, axis=0)
final.to_csv(os.path.join(root_output, 'filesForR', 'w_sensitivity_assignments.csv'), index=False)
