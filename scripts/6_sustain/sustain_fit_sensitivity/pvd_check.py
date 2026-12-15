#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Created on Tue Dec 15 15:41:40 2026

@author: earnestt1234
"""

import os

import matplotlib.pyplot as plt

from atstaging import component_order
from atstaging.config import get, set_config
from atstaging.plotting import set_font_properties, staging_colors
from atstaging.sustain import SustainManager

# setup
set_config('main')
set_font_properties(5)
scolors = staging_colors()
comp_order = component_order(dash=True)

root_output = get('output_directory')
odir = os.path.join(root_output, 'plots', 'sustain', 'pvd')
os.makedirs(odir, exist_ok=True)

# Load data
training = SustainManager(os.path.join(root_output, 'sustain', 'training_w2.0'))
training.update_output_folder(os.path.join(root_output, 'sustain', 'training_w2.0'))
training.sustain.biomarker_labels = [
    x.replace('WScore', '').replace('PAC', 'PAC-').replace('PTC','PTC-')
    for x in training.sustain.biomarker_labels
]

biomarker_order = [training.sustain.biomarker_labels.index(s) for s in comp_order]

# Plot
training.plot_pvd(3, biomarker_order=biomarker_order)