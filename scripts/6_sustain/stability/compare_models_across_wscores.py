#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Created on Mon Dec 21 11:12:06 2026

@author: earnestt1234
"""

import os

import numpy as np
import pandas as pd
from scipy.optimize import linear_sum_assignment
from scipy.spatial.distance import cdist

from atstaging.config import get, set_config
from atstaging.sustain import SustainManager

wrange = np.arange(1.5, 3.6, step=0.1)
model_names = [f'training_w{str(round(w, 1))}' for w in np.arange(1.5, 3.6, step=0.1)]
model_names = ['training' if name == 'training_w2.5' else name for name in model_names]

# setup
set_config('main')
root_output = get('output_directory')

# load training sustain
training = SustainManager(os.path.join(root_output, 'sustain', 'training'))
training.update_output_folder(os.path.join(root_output, 'sustain', 'training'))
t_sequence = training.load_pickled_results(3, key='samples_sequence')
_, t_subtype_order = training.map_subtype_indexing(n_subtypes=3, verbose=False)

sustain_models = []
sequences = []
subtype_orders = []
for name in model_names:
    sustain = SustainManager(os.path.join(root_output, 'sustain', name))
    sustain.update_output_folder(os.path.join(root_output, 'sustain', name))
    sequence = sustain.load_pickled_results(3, key='samples_sequence')
    
    sequence_avg = sequence.mean(axis=2)
    dist = cdist(training.frequency_based_biomarker_ordering(n_subtypes=3), sequence_avg)
    _, subtype_order = linear_sum_assignment(dist)

    sustain_models.append(sustain)
    sequences.append(sequence)
    subtype_orders.append(subtype_order)
    
    
# helper func
def cosine_similarity(x, y):
    num = np.dot(x, y)
    den = np.linalg.norm(x) * np.linalg.norm(y)
    return (num/den)

biomarker_indices = list(range(sustain.n_biomarkers))
rows = []
for nseq, sequence in enumerate(sequences):
    for i in biomarker_indices:
        t_prob_position = (t_sequence == i).mean(axis=2)
        other_prob_position = (sequence == i).mean(axis=2)
        for j in range(3):
            ind_a = t_subtype_order[j]
            ind_b = subtype_orders[nseq][j]
            row = {}
            sim = cosine_similarity(t_prob_position[ind_a, :], other_prob_position[ind_b, :])
            row['name'] = model_names[nseq]
            row['biomarker'] = training.sustain.biomarker_labels[i]
            row['subtype'] = ['S1', 'S2', 'S3'][j]
            row['sim'] = sim
            rows.append(row)
            
df = pd.DataFrame(rows)
#%% avg across biomarkers

import matplotlib.pyplot as plt
import seaborn as sns

avg = df.groupby(['name', 'subtype'])['sim'].mean().reset_index()

plt.figure(dpi=300)
sns.lineplot(avg, x='name', y='sim', hue='subtype')
plt.ylim(0, 1.05)
plt.xticks(rotation=45, ha='right')