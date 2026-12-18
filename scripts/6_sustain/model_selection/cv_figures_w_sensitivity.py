import os

import matplotlib.pyplot as plt
import numpy as np

from atstaging.config import get, set_config
from atstaging.plotting import set_font_properties
from atstaging.sustain import SustainManager

# set configuration
set_config('main')
cv_folds = 10

# Load sustain models
root_output = get('output_directory')
training_dir = os.path.join(root_output, 'sustain', 'training')
training = SustainManager(training_dir)
training.update_output_folder(training_dir)
# training_cvic_path = os.path.join(training_dir, 'cvic', 'cvic.npy')

wlo_dir = os.path.join(root_output, 'sustain', 'training_w2.0')
wlo = SustainManager(wlo_dir)
wlo.update_output_folder(wlo_dir)

whi_dir = os.path.join(root_output, 'sustain', 'training_w3.0')
whi = SustainManager(whi_dir)
whi.update_output_folder(whi_dir)

# helper func for loading/saving CVIC
def load_saved_CV_metrics(sustain_manager):
    opath_cvic = os.path.join(sustain_manager.sustain.output_folder, 'cvic', 'cvic.npy')
    opath_llmat = os.path.join(sustain_manager.sustain.output_folder, 'cvic', 'llmat.npy')
    if os.path.isfile(opath_cvic):
        CVIC = np.load(opath_cvic)
        loglike_matrix = np.load(opath_llmat)
    else:
        test_idxs = sustain_manager.load_test_indices(cv_folds)
        CVIC, loglike_matrix = sustain_manager.sustain.cross_validate_sustain_model(test_idxs)
        os.makedirs(os.path.join(sustain_manager.sustain.output_folder, 'cvic'), exist_ok=True)
        np.save(opath_cvic, CVIC)
        np.save(opath_llmat, loglike_matrix)

    return CVIC, loglike_matrix

# Load
train_cvic, train_llmat = load_saved_CV_metrics(training)
wlo_cvic, wlo_llmat = load_saved_CV_metrics(wlo)
whi_cvic, whi_llmat = load_saved_CV_metrics(whi)

def minmax_norm(a):
    return (a - a.min()) / (a.max() - a.min())

# Plot
# set_font_properties(6)
plt.figure(dpi=300)
_ = training.plot_cvic(train_cvic[:5])
_ = wlo.plot_cvic(wlo_cvic)
_ = whi.plot_cvic(whi_cvic)

plt.figure(dpi=300)
_ = training.plot_cvic(minmax_norm(train_cvic[:5]))
_ = wlo.plot_cvic(minmax_norm(wlo_cvic))
_ = whi.plot_cvic(minmax_norm(whi_cvic))


# # plotting output
# odir = os.path.join(root_output, 'plots', 'sustain', 'model_selection')
# os.makedirs(odir, exist_ok=True)

# # CVIC curve
# plt.figure(figsize=(3.46, 3.46))
# _ = training.plot_cvic(training_CVIC)
# plt.tight_layout()
# plt.savefig(os.path.join(odir, 'training_cvic.svg'))

# # CV likelihood
# plt.figure(figsize=(3.46, 3.46))
# _ = training.plot_cv_loglikelihood(training_loglike_matrix)
# plt.tight_layout()
# plt.savefig(os.path.join(odir, 'training_cv_likelihood.svg'))
