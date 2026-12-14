# Sepsis prediction with time-series deep learning and conformal prediction

Code accompanying:

> Dalal S, Khaleghi Ardabili A, Bonavia AS. **Time-series deep learning and conformal prediction for improved sepsis diagnosis in primarily non-ICU hospitalized patients.** *Computers in Biology and Medicine* 193 (2025) 110497. [doi:10.1016/j.compbiomed.2025.110497](https://doi.org/10.1016/j.compbiomed.2025.110497)

The model predicts Sepsis-3 onset **24, 12 and 6 hours** in advance. It uses only 18 routine laboratory values plus age and gender, so it can work outside the ICU, where vital signs are recorded less often. Its main parts:

- **Masking instead of imputation.** Missing values are set to `-1`, and a masking layer skips them.
- **Weighted input layer.** Trainable exponential-decay weights give more importance to recent measurements.
- **LSTM encoder–decoder with self-attention.**
- **Conformal prediction.** Patients who fit neither trust set are labeled *indeterminate* instead of being forced into a prediction, which reduces false alarms.

The model is trained and tested internally on **MIMIC-IV v2.2** and validated externally on **eICU-CRD v2.0**.

| Horizon | AUROC (MIMIC-IV test set) | AUROC (eICU-CRD, external) |
|---|---|---|
| 6 h  | 0.997 | 0.971 |
| 12 h | 0.978 | 0.959 |
| 24 h | 0.956 | 0.904 |

---

## Repository structure

```
.
├── sql/
│   ├── mimic_septic_cohort.sql        # Septic cohort + lab features (BigQuery)
│   ├── mimic_nonseptic_cohort.sql     # Non-septic controls + lab features (BigQuery)
│   └── mimic_dataset_union.sql        # Combines the two into one table
├── notebooks/
│   ├── 01_data_visualization_mimic.ipynb
│   ├── 02_preprocess_mimic.ipynb
│   ├── 03_preprocess_eicu.ipynb
│   ├── 04_sepsis_24h.ipynb
│   ├── 05_sepsis_12h.ipynb
│   └── 06_sepsis_6h.ipynb
├── requirements.txt
├── CITATION.cff
└── README.md
```

| Notebook | Contents |
|---|---|
| `01_data_visualization_mimic` | Exploratory analysis: sepsis onset times measured from hospital and ICU admission, how often and when labs and vitals are measured, and missing-data analysis at the 6, 12 and 24 h horizons. Optional. |
| `02_preprocess_mimic` | MIMIC-IV preprocessing: missingness filter, winsorization, distribution checks (skewness, kurtosis, VIF, correlation), log transform, min–max normalization, one-hot encoding. |
| `03_preprocess_eicu` | The same preprocessing for the external eICU-CRD cohort. |
| `04_sepsis_24h` / `05_sepsis_12h` / `06_sepsis_6h` | Model construction, training, test-set evaluation, permutation feature importance, conformal prediction and external validation on eICU-CRD, one notebook per horizon. |

---

## Data access

**No patient data, trained models or results are included in this repository.** Both databases need credentialed access through [PhysioNet](https://physionet.org/):

- MIMIC-IV v2.2: https://physionet.org/content/mimiciv/2.2/
- eICU-CRD v2.0: https://physionet.org/content/eicu-crd/2.0/

To query them on BigQuery:

1. Complete PhysioNet credentialing and sign both data use agreements.
2. Request BigQuery access to the `physionet-data` project ([guide](https://mimic.mit.edu/docs/gettingstarted/cloud/bigquery.html)).
3. Create your own Google Cloud project for billing and for storing the intermediate tables.

> **MIMIC-IV version.** The SQL was written for MIMIC-IV **v2.2** (accessed June 2024) and uses the unversioned datasets `physionet-data.mimiciv_hosp`, `mimiciv_icu` and `mimiciv_derived`. PhysioNet has since moved those names to a newer release (v3.1), and v2.2 remains available under versioned names (for example `mimiciv_v2_2_hosp` and `mimiciv_v2_2_icu`). To reproduce the published cohort, edit the dataset names in `sql/` to the v2.2 versions. Check the `physionet-data` project for the exact name of the matching `derived` dataset. Running against v3.1 will produce a different cohort.

---

## Setup

```bash
git clone https://github.com/<your-org>/sepsis-conformal-prediction.git
cd sepsis-conformal-prediction
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
gcloud auth application-default login     # for BigQuery access
```

The exact package versions used originally were not recorded. The code uses Keras 2-style APIs (`keras.backend`, `.h5` models with custom objects), so `requirements.txt` pins TensorFlow below 2.16, the release where Keras 3 became the default. A GPU is optional.

---

## Reproducing the analysis

### 1. Build the MIMIC-IV dataset (`sql/`)

1. Run `mimic_septic_cohort.sql` and save the result as a table, for example `MIMIC_features.mimic_sepsis`.
2. Run `mimic_nonseptic_cohort.sql` and save it as `MIMIC_features.mimic_no_sepsis`.
3. Run `mimic_dataset_union.sql` to create `MIMIC_features.mimic_dataset`.

Cohort definitions:

- **Septic:** admissions linked to an ICU stay flagged in `mimiciv_derived.sepsis3`. Onset is `GREATEST(sofa_time, suspected_infection_time)`, it must be at least 24 h after admission, and only the first onset per admission is kept.
- **Non-septic controls:** admissions lasting at least 24 h for patients never flagged in `sepsis3`. Each is given a random pseudo-onset at least 24 h after admission. `RAND()` is not seeded, so save the table once and reuse it.
- **Features:** for each of 18 labs (bicarbonate, base excess, BUN, WBC, anion gap, calcium, chloride, creatinine, sodium, hemoglobin, hematocrit, lactate, pH, pCO₂, platelets, glucose, potassium, PTT), the value closest to 6, 12 and 24 h before onset, taken from the 6–12 h, 12–18 h and 24–30 h windows. Demographic and admission fields are also extracted.

**eICU-CRD:** the extraction query is not included. Septic patients were identified by the term "sepsis" in `diagnosisstring`, and the same 6/12/24 h lab windows were applied (manuscript §2.4). `03_preprocess_eicu` expects the table at `eICU_features.eicu_dataset`.

### 2. Configure and run the notebooks

Replace `YOUR_GCP_PROJECT_ID` in notebooks `01`–`03` with your own Google Cloud project ID. Never commit credentials or service-account keys. Then run the notebooks in order from inside `notebooks/`:

| Step | Reads | Writes |
|---|---|---|
| `02_preprocess_mimic` | BigQuery table (first run: uncomment the query cell) → `before_preprocess.csv` | `mimic_dataset_no_impute.csv` |
| `03_preprocess_eicu` | BigQuery table → `before_eicu_preprocess.csv` | `eicu_dataset_no_impute.csv` |
| `04`–`06` model notebooks | both `*_no_impute.csv` files | `sepsis_masked_model_{24h,12h,6h}_transformer.h5`, training logs, metrics, ROC, feature-importance and conformal-prediction CSVs |

All outputs go to the working directory and are excluded by `.gitignore`.

---

## Methods summary

**Preprocessing (both datasets).**

1. Missingness score: 1 point for each lab panel (CBC, blood gas, chemistry, coagulation) with no values at 6 h. Patients scoring 3 or 4 are excluded, without reference to the outcome.
2. Two-sided winsorization at 0.5 %.
3. `log1p` transform of WBC.
4. Min–max scaling of numeric features, including age.
5. One-hot encoding of gender.
6. No imputation.

**Model.**

- Input shape: `[samples, time_steps, 18 labs + 3 demographics]`, with 1, 2 or 3 time steps for the 24 h, 12 h and 6 h models.
- Layers: `Masking(-1)` → `WeightedInputLayer` (weight = β·exp(−α·Δt)) → `LSTM(64)` → self-attention → `Dense(64, ReLU)` → `Dense(1, sigmoid)`.
- Training: Adam (lr 1e-3), binary cross-entropy, batch size 256, early stopping on validation loss (patience 5), 80/20 train–test split (`random_state=42`).

**Conformal prediction** (after Shashikumar et al., *npj Digit Med* 2021):

- Trust sets are misclassified training patients with more than 20 % missing data: non-septic patients with predicted risk > 0.8 and septic patients with predicted risk < 0.2, undersampled to equal size.
- Nonconformity is the mean Euclidean distance to a trust set.
- A test patient is *indeterminate* if p ≤ 0.05 for both trust sets.
- The MIMIC-IV trust sets are reused unchanged for eICU-CRD.

## Known limitations of the code

- Seeds are set for the train–test split and the trust-set sampling, but not for TensorFlow training or the permutation-importance shuffles. Reruns will therefore differ slightly from the published numbers.
- The summary-statistics cells at the end of the preprocessing notebooks undo the age scaling with fixed bounds (18–103 for MIMIC-IV, 2–89 for eICU-CRD).
- The conformal prediction loop runs per patient in Python and is slow on the full eICU-CRD cohort.
- The model layer and output files are named `*_transformer`. Despite the name, the architecture is LSTM + attention.

---

## Data use and privacy

The derived CSVs, trained models (`*.h5`) and per-patient result files produced by this code come from credentialed data. PhysioNet asks that derived datasets and models be treated as sensitive and shared only through PhysioNet under the same data use agreement. `.gitignore` excludes them. Before committing, also clear all notebook outputs, because cells such as `print(df)` display patient-level rows:

```bash
jupyter nbconvert --clear-output --inplace notebooks/*.ipynb
```

## Citation

Please cite the article (see `CITATION.cff`, or use **Cite this repository** on GitHub), as well as MIMIC-IV (Johnson et al., *Sci Data* 2023), eICU-CRD (Pollard et al., *Sci Data* 2018) and PhysioNet.

```bibtex
@article{dalal2025sepsis,
  title   = {Time-series deep learning and conformal prediction for improved sepsis diagnosis in primarily Non-ICU hospitalized patients},
  author  = {Dalal, Shaunak and Khaleghi Ardabili, Ahad and Bonavia, Anthony S.},
  journal = {Computers in Biology and Medicine},
  volume  = {193},
  pages   = {110497},
  year    = {2025},
  doi     = {10.1016/j.compbiomed.2025.110497}
}
```

## Acknowledgements

Funded by the National Institute of General Medical Sciences (R35GM150695, A.S.B.). We thank Drs. Shamim Nemati and Supreeth Shashikumar for sharing a MATLAB implementation of the conformal prediction module.
