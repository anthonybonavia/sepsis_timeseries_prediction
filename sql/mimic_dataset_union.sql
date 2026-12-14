-- Combine the septic and non-septic cohorts into the table read by
-- notebooks/02_preprocess_mimic.ipynb. Assumes the two query results were
-- saved as tables in your own project; replace YOUR_GCP_PROJECT_ID and the
-- table names as needed.
CREATE OR REPLACE TABLE `YOUR_GCP_PROJECT_ID.MIMIC_features.mimic_dataset` AS
SELECT * FROM `YOUR_GCP_PROJECT_ID.MIMIC_features.mimic_sepsis`
UNION ALL
SELECT * FROM `YOUR_GCP_PROJECT_ID.MIMIC_features.mimic_no_sepsis`;
