-- MIMIC-IV cohort extraction for: Dalal, Khaleghi Ardabili & Bonavia,
-- Comput Biol Med 193 (2025) 110497. https://doi.org/10.1016/j.compbiomed.2025.110497
--
-- Written for MIMIC-IV v2.2 on Google BigQuery (physionet-data project).
-- The unversioned datasets referenced below (mimiciv_hosp, mimiciv_icu,
-- mimiciv_derived) now point to a newer MIMIC-IV release. To reproduce the
-- published cohort, change them to the versioned v2.2 datasets
-- (e.g. mimiciv_v2_2_hosp); see README.md.
--
-- SEPTIC cohort (sepsis_label = 1): Sepsis-3 onset >= 24 h after admission;
-- lab values closest to 6, 12 and 24 h before onset.
-- Save the result, UNION ALL with mimic_nonseptic_cohort.sql, as MIMIC_features.mimic_dataset.

WITH sepsis_times AS (
  SELECT
    hosp.subject_id,
    hosp.hadm_id,
    hosp.race,
    hosp.marital_status,
    hosp.insurance,
    pat.gender,
    age.age,
    hosp.admission_location,
    hosp.admission_type,
    hosp.admittime,
    hosp.dischtime,
    sep.suspected_infection_time,
    sep.sofa_time,
    TIMESTAMP_DIFF(TIMESTAMP(hosp.dischtime), TIMESTAMP(hosp.admittime), DAY) AS los,
    GREATEST(TIMESTAMP(sep.sofa_time), TIMESTAMP(sep.suspected_infection_time)) AS
sepsis_onset_time,
    TIMESTAMP_DIFF(GREATEST(TIMESTAMP(sep.sofa_time),
TIMESTAMP(sep.suspected_infection_time)), TIMESTAMP(hosp.admittime), HOUR) AS
hours_before_onset,
    ROW_NUMBER() OVER(PARTITION BY hosp.subject_id, hosp.hadm_id ORDER BY
GREATEST(TIMESTAMP(sep.sofa_time), TIMESTAMP(sep.suspected_infection_time))) AS rn
  FROM
    physionet-data.mimiciv_hosp.admissions hosp
    INNER JOIN physionet-data.mimiciv_icu.icustays icu
    ON hosp.subject_id = icu.subject_id AND hosp.hadm_id = icu.hadm_id
    LEFT JOIN physionet-data.mimiciv_derived.sepsis3 sep
    ON icu.subject_id = sep.subject_id AND icu.stay_id = sep.stay_id
    LEFT JOIN physionet-data.mimiciv_derived.age age
    ON age.subject_id = hosp.subject_id AND age.hadm_id = hosp.hadm_id
    LEFT JOIN physionet-data.mimiciv_hosp.patients pat
    ON pat.subject_id = hosp.subject_id
  WHERE
    TIMESTAMP_DIFF(GREATEST(TIMESTAMP(sep.sofa_time),
TIMESTAMP(sep.suspected_infection_time)), TIMESTAMP(hosp.admittime), HOUR) >= 24
    AND sep.sepsis3 IS NOT NULL

),

sep_time_hosp as(
SELECT *
FROM sepsis_times
WHERE rn = 1
),

wbc_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        complete_blood_count.wbc AS wbc,
        complete_blood_count.charttime AS wbc_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.complete_blood_count complete_blood_count
       ON
        complete_blood_count.subject_id = sep_time_hosp.subject_id
        AND complete_blood_count.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_wbc AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        wbc_charttime,
        wbc,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(wbc_charttime), MINUTE) / 60.0 -
6.0) AS wbc6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(wbc_charttime), Minute) /60.0 - 6.0))
AS row_num
       FROM
        wbc_data
       WHERE
        wbc IS NOT NULL

        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(wbc_charttime), minute) between
360 and 719
  ),

  hour_12_wbc AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        wbc_charttime,
        wbc,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(wbc_charttime), MINUTE) / 60.0 -
12.0) AS wbc12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(wbc_charttime), Minute) /60.0 - 12.0))
AS row_num
       FROM
        wbc_data
       WHERE
        wbc IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(wbc_charttime), minute) between
720 and 1079
  ),

  hour_24_wbc AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        wbc_charttime,
        wbc,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(wbc_charttime), MINUTE) / 60.0 -
24.0) AS wbc12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(wbc_charttime), Minute) /60.0 - 24.0))
AS row_num
       FROM
        wbc_data
       WHERE
        wbc IS NOT NULL

        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(wbc_charttime), minute) between
1440 and 1799
  ),

platelet_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        complete_blood_count.platelet AS platelet,
        complete_blood_count.charttime AS platelet_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.complete_blood_count complete_blood_count
       ON
        complete_blood_count.subject_id = sep_time_hosp.subject_id
        AND complete_blood_count.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_platelet AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        platelet_charttime,
        platelet,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(platelet_charttime), MINUTE) /
60.0 - 6.0) AS platelet6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(platelet_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        platelet_data
       WHERE
        platelet IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(platelet_charttime), minute)
between 360 and 719
  ),

  hour_12_platelet AS (

       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        platelet_charttime,
        platelet,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(platelet_charttime), MINUTE) /
60.0 - 12.0) AS platelet12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(platelet_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        platelet_data
       WHERE
        platelet IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(platelet_charttime), minute)
between 720 and 1079
  ),

  hour_24_platelet AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        platelet_charttime,
        platelet,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(platelet_charttime), MINUTE) /
60.0 - 24.0) AS platelet12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(platelet_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        platelet_data
       WHERE
        platelet IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(platelet_charttime), minute)
between 1440 and 1799
  ),

  hematocrit_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        complete_blood_count.hematocrit AS hematocrit,
        complete_blood_count.charttime AS hematocrit_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.complete_blood_count complete_blood_count
       ON
        complete_blood_count.subject_id = sep_time_hosp.subject_id
        AND complete_blood_count.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_hematocrit AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        hematocrit_charttime,
        hematocrit,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hematocrit_charttime), MINUTE) /
60.0 - 6.0) AS hematocrit6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hematocrit_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        hematocrit_data
       WHERE
        hematocrit IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hematocrit_charttime), minute)
between 360 and 719
  ),

  hour_12_hematocrit AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,

        hematocrit_charttime,
        hematocrit,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hematocrit_charttime), MINUTE) /
60.0 - 12.0) AS hematocrit12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hematocrit_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        hematocrit_data
       WHERE
        hematocrit IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hematocrit_charttime), minute)
between 720 and 1079
  ),

  hour_24_hematocrit AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        hematocrit_charttime,
        hematocrit,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hematocrit_charttime), MINUTE) /
60.0 - 24.0) AS hematocrit12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hematocrit_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        hematocrit_data
       WHERE
        hematocrit IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hematocrit_charttime), minute)
between 1440 and 1799
  ),
hemoglobin_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        complete_blood_count.hemoglobin AS hemoglobin,
        complete_blood_count.charttime AS hemoglobin_charttime,

        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.complete_blood_count complete_blood_count
       ON
        complete_blood_count.subject_id = sep_time_hosp.subject_id
        AND complete_blood_count.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_hemoglobin AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        hemoglobin_charttime,
        hemoglobin,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hemoglobin_charttime), MINUTE) /
60.0 - 6.0) AS hemoglobin6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hemoglobin_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        hemoglobin_data
       WHERE
        hemoglobin IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hemoglobin_charttime), minute)
between 360 and 719
  ),

  hour_12_hemoglobin AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        hemoglobin_charttime,
        hemoglobin,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hemoglobin_charttime), MINUTE) /
60.0 - 12.0) AS hemoglobin12_diff,

        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hemoglobin_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        hemoglobin_data
       WHERE
        hemoglobin IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hemoglobin_charttime), minute)
between 720 and 1079
  ),

  hour_24_hemoglobin AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        hemoglobin_charttime,
        hemoglobin,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hemoglobin_charttime), MINUTE) /
60.0 - 24.0) AS hemoglobin12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hemoglobin_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        hemoglobin_data
       WHERE
        hemoglobin IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(hemoglobin_charttime), minute)
between 1440 and 1799
  ),

glucose_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        bg.glucose AS glucose,
        bg.charttime AS glucose_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM

        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.bg bg
       ON
        bg.subject_id = sep_time_hosp.subject_id
        AND bg.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_glucose AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        glucose_charttime,
        glucose,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(glucose_charttime), MINUTE) /
60.0 - 6.0) AS glucose6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(glucose_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        glucose_data
       WHERE
        glucose IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(glucose_charttime), minute)
between 360 and 719
  ),

  hour_12_glucose AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        glucose_charttime,
        glucose,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(glucose_charttime), MINUTE) /
60.0 - 12.0) AS glucose12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(glucose_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM

        glucose_data
       WHERE
        glucose IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(glucose_charttime), minute)
between 720 and 1079
  ),

  hour_24_glucose AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        glucose_charttime,
        glucose,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(glucose_charttime), MINUTE) /
60.0 - 24.0) AS glucose12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(glucose_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        glucose_data
       WHERE
        glucose IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(glucose_charttime), minute)
between 1440 and 1799
  ),

lactate_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        bg.lactate AS lactate,
        bg.charttime AS lactate_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.bg bg
       ON
        bg.subject_id = sep_time_hosp.subject_id

        AND bg.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_lactate AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        lactate_charttime,
        lactate,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(lactate_charttime), MINUTE) /
60.0 - 6.0) AS lactate6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(lactate_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        lactate_data
       WHERE
        lactate IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(lactate_charttime), minute)
between 360 and 719
  ),

  hour_12_lactate AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        lactate_charttime,
        lactate,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(lactate_charttime), MINUTE) /
60.0 - 12.0) AS lactate12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(lactate_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        lactate_data
       WHERE
        lactate IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(lactate_charttime), minute)
between 720 and 1079

  ),

  hour_24_lactate AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        lactate_charttime,
        lactate,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(lactate_charttime), MINUTE) /
60.0 - 24.0) AS lactate12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(lactate_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        lactate_data
       WHERE
        lactate IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(lactate_charttime), minute)
between 1440 and 1799
  ),

alt_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        enzyme.alt AS alt,
        enzyme.charttime AS alt_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.enzyme enzyme
       ON
        enzyme.subject_id = sep_time_hosp.subject_id
        AND enzyme.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_alt AS (
       SELECT

        subject_id,
        hadm_id,
        sepsis_onset_time,
        alt_charttime,
        alt,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(alt_charttime), MINUTE) / 60.0 -
6.0) AS alt6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(alt_charttime), Minute) /60.0 - 6.0))
AS row_num
       FROM
        alt_data
       WHERE
        alt IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(alt_charttime), minute) between
360 and 719
  ),

  hour_12_alt AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        alt_charttime,
        alt,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(alt_charttime), MINUTE) / 60.0 -
12.0) AS alt12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(alt_charttime), Minute) /60.0 - 12.0))
AS row_num
       FROM
        alt_data
       WHERE
        alt IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(alt_charttime), minute) between
720 and 1079
  ),

  hour_24_alt AS (
       SELECT

        subject_id,
        hadm_id,
        sepsis_onset_time,
        alt_charttime,
        alt,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(alt_charttime), MINUTE) / 60.0 -
24.0) AS alt12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(alt_charttime), Minute) /60.0 - 24.0))
AS row_num
       FROM
        alt_data
       WHERE
        alt IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(alt_charttime), minute) between
1440 and 1799
  ),

ph_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        bg.ph AS ph,
        bg.charttime AS ph_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        `physionet-data.mimiciv_derived.bg` bg
       ON
        bg.subject_id = sep_time_hosp.subject_id
        AND bg.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_ph AS (
       SELECT
        subject_id,
        hadm_id,

        sepsis_onset_time,
        ph_charttime,
        ph,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ph_charttime), MINUTE) / 60.0 -
6.0) AS ph6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ph_charttime), Minute) /60.0 - 6.0))
AS row_num
       FROM
        ph_data
       WHERE
        ph IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ph_charttime), minute) between
360 and 719
  ),

  hour_12_ph AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        ph_charttime,
        ph,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ph_charttime), MINUTE) / 60.0 -
12.0) AS ph12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ph_charttime), Minute) /60.0 - 12.0))
AS row_num
       FROM
        ph_data
       WHERE
        ph IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ph_charttime), minute) between
720 and 1079
  ),

  hour_24_ph AS (
       SELECT
        subject_id,
        hadm_id,

        sepsis_onset_time,
        ph_charttime,
        ph,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ph_charttime), MINUTE) / 60.0 -
24.0) AS ph12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ph_charttime), Minute) /60.0 - 24.0))
AS row_num
       FROM
        ph_data
       WHERE
        ph IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ph_charttime), minute) between
1440 and 1799
  ),

ptt_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        coagulation.ptt AS ptt,
        coagulation.charttime AS ptt_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.coagulation coagulation
       ON
        coagulation.subject_id = sep_time_hosp.subject_id
        AND coagulation.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_ptt AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        ptt_charttime,
        ptt,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ptt_charttime), MINUTE) / 60.0 -
6.0) AS ptt6_diff,

        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ptt_charttime), Minute) /60.0 - 6.0))
AS row_num
       FROM
        ptt_data
       WHERE
        ptt IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ptt_charttime), minute) between
360 and 719
  ),

  hour_12_ptt AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        ptt_charttime,
        ptt,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ptt_charttime), MINUTE) / 60.0 -
12.0) AS ptt12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ptt_charttime), Minute) /60.0 - 12.0))
AS row_num
       FROM
        ptt_data
       WHERE
        ptt IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ptt_charttime), minute) between
720 and 1079
  ),

  hour_24_ptt AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        ptt_charttime,
        ptt,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ptt_charttime), MINUTE) / 60.0 -
24.0) AS ptt12_diff,

        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ptt_charttime), Minute) /60.0 - 24.0))
AS row_num
       FROM
        ptt_data
       WHERE
        ptt IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(ptt_charttime), minute) between
1440 and 1799
  ),

pco2_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        bg.pco2 AS pco2,
        bg.charttime AS pco2_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.bg bg
       ON
        bg.subject_id = sep_time_hosp.subject_id
        AND bg.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_pco2 AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        pco2_charttime,
        pco2,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(pco2_charttime), MINUTE) / 60.0
- 6.0) AS pco26_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(pco2_charttime), Minute) /60.0 - 6.0))
AS row_num

       FROM
        pco2_data
       WHERE
        pco2 IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(pco2_charttime), minute) between
360 and 719
  ),

  hour_12_pco2 AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        pco2_charttime,
        pco2,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(pco2_charttime), MINUTE) / 60.0
- 12.0) AS pco212_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(pco2_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        pco2_data
       WHERE
        pco2 IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(pco2_charttime), minute) between
720 and 1079
  ),

  hour_24_pco2 AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        pco2_charttime,
        pco2,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(pco2_charttime), MINUTE) / 60.0
- 24.0) AS pco212_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(pco2_charttime), Minute) /60.0 -
24.0)) AS row_num

       FROM
        pco2_data
       WHERE
        pco2 IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(pco2_charttime), minute) between
1440 and 1799
  ),

  bicarbonate_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        chemistry.bicarbonate AS bicarbonate,
        chemistry.charttime AS bicarbonate_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.chemistry chemistry
       ON
        chemistry.subject_id = sep_time_hosp.subject_id
        AND chemistry.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_bicarbonate AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        bicarbonate_charttime,
        bicarbonate,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bicarbonate_charttime), MINUTE)
/ 60.0 - 6.0) AS bicarbonate6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bicarbonate_charttime), Minute) /60.0
- 6.0)) AS row_num
       FROM
        bicarbonate_data

       WHERE
        bicarbonate IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bicarbonate_charttime), minute)
between 360 and 719
  ),

  hour_12_bicarbonate AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        bicarbonate_charttime,
        bicarbonate,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bicarbonate_charttime), MINUTE)
/ 60.0 - 12.0) AS bicarbonate12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bicarbonate_charttime), Minute) /60.0
- 12.0)) AS row_num
       FROM
        bicarbonate_data
       WHERE
        bicarbonate IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bicarbonate_charttime), minute)
between 720 and 1079
  ),

  hour_24_bicarbonate AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        bicarbonate_charttime,
        bicarbonate,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bicarbonate_charttime), MINUTE)
/ 60.0 - 24.0) AS bicarbonate12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bicarbonate_charttime), Minute) /60.0
- 24.0)) AS row_num
       FROM
        bicarbonate_data

       WHERE
        bicarbonate IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bicarbonate_charttime), minute)
between 1440 and 1799
  ),

aniongap_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        chemistry.aniongap AS aniongap,
        chemistry.charttime AS aniongap_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.chemistry chemistry
       ON
        chemistry.subject_id = sep_time_hosp.subject_id
        AND chemistry.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_aniongap AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        aniongap_charttime,
        aniongap,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(aniongap_charttime), MINUTE) /
60.0 - 6.0) AS aniongap6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(aniongap_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        aniongap_data
       WHERE
        aniongap IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(aniongap_charttime), minute)
between 360 and 719
  ),

  hour_12_aniongap AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        aniongap_charttime,
        aniongap,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(aniongap_charttime), MINUTE) /
60.0 - 12.0) AS aniongap12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(aniongap_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        aniongap_data
       WHERE
        aniongap IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(aniongap_charttime), minute)
between 720 and 1079
  ),

  hour_24_aniongap AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        aniongap_charttime,
        aniongap,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(aniongap_charttime), MINUTE) /
60.0 - 24.0) AS aniongap12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(aniongap_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        aniongap_data
       WHERE
        aniongap IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(aniongap_charttime), minute)
between 1440 and 1799
  ),

bun_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        chemistry.bun AS bun,
        chemistry.charttime AS bun_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.chemistry chemistry
       ON
        chemistry.subject_id = sep_time_hosp.subject_id
        AND chemistry.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_bun AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        bun_charttime,
        bun,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bun_charttime), MINUTE) / 60.0 -
6.0) AS bun6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bun_charttime), Minute) /60.0 - 6.0))
AS row_num
       FROM
        bun_data
       WHERE
        bun IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bun_charttime), minute) between
360 and 719
  ),

  hour_12_bun AS (
       SELECT
        subject_id,
        hadm_id,

        sepsis_onset_time,
        bun_charttime,
        bun,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bun_charttime), MINUTE) / 60.0 -
12.0) AS bun12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bun_charttime), Minute) /60.0 - 12.0))
AS row_num
       FROM
        bun_data
       WHERE
        bun IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bun_charttime), minute) between
720 and 1079
  ),

  hour_24_bun AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        bun_charttime,
        bun,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bun_charttime), MINUTE) / 60.0 -
24.0) AS bun12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bun_charttime), Minute) /60.0 - 24.0))
AS row_num
       FROM
        bun_data
       WHERE
        bun IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(bun_charttime), minute) between
1440 and 1799
  ),

  calcium_data AS (
       SELECT
        sep_time_hosp.subject_id,

        sep_time_hosp.hadm_id,
        chemistry.calcium AS calcium,
        chemistry.charttime AS calcium_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.chemistry chemistry
       ON
        chemistry.subject_id = sep_time_hosp.subject_id
        AND chemistry.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_calcium AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        calcium_charttime,
        calcium,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(calcium_charttime), MINUTE) /
60.0 - 6.0) AS calcium6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(calcium_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        calcium_data
       WHERE
        calcium IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(calcium_charttime), minute)
between 360 and 719
  ),

  hour_12_calcium AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        calcium_charttime,
        calcium,

        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(calcium_charttime), MINUTE) /
60.0 - 12.0) AS calcium12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(calcium_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        calcium_data
       WHERE
        calcium IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(calcium_charttime), minute)
between 720 and 1079
  ),

  hour_24_calcium AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        calcium_charttime,
        calcium,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(calcium_charttime), MINUTE) /
60.0 - 24.0) AS calcium12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(calcium_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        calcium_data
       WHERE
        calcium IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(calcium_charttime), minute)
between 1440 and 1799
  ),
chloride_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        chemistry.chloride AS chloride,
        chemistry.charttime AS chloride_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM

        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.chemistry chemistry
       ON
        chemistry.subject_id = sep_time_hosp.subject_id
        AND chemistry.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_chloride AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        chloride_charttime,
        chloride,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(chloride_charttime), MINUTE) /
60.0 - 6.0) AS chloride6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(chloride_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        chloride_data
       WHERE
        chloride IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(chloride_charttime), minute)
between 360 and 719
  ),

  hour_12_chloride AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        chloride_charttime,
        chloride,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(chloride_charttime), MINUTE) /
60.0 - 12.0) AS chloride12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(chloride_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM

        chloride_data
       WHERE
        chloride IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(chloride_charttime), minute)
between 720 and 1079
  ),

  hour_24_chloride AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        chloride_charttime,
        chloride,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(chloride_charttime), MINUTE) /
60.0 - 24.0) AS chloride12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(chloride_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        chloride_data
       WHERE
        chloride IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(chloride_charttime), minute)
between 1440 and 1799
  ),

creatinine_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        chemistry.creatinine AS creatinine,
        chemistry.charttime AS creatinine_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.chemistry chemistry
       ON
        chemistry.subject_id = sep_time_hosp.subject_id

        AND chemistry.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_creatinine AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        creatinine_charttime,
        creatinine,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(creatinine_charttime), MINUTE) /
60.0 - 6.0) AS creatinine6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(creatinine_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        creatinine_data
       WHERE
        creatinine IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(creatinine_charttime), minute)
between 360 and 719
  ),

  hour_12_creatinine AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        creatinine_charttime,
        creatinine,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(creatinine_charttime), MINUTE) /
60.0 - 12.0) AS creatinine12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(creatinine_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        creatinine_data
       WHERE
        creatinine IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(creatinine_charttime), minute)
between 720 and 1079

  ),

  hour_24_creatinine AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        creatinine_charttime,
        creatinine,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(creatinine_charttime), MINUTE) /
60.0 - 24.0) AS creatinine12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(creatinine_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        creatinine_data
       WHERE
        creatinine IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(creatinine_charttime), minute)
between 1440 and 1799
  ),

potassium_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        chemistry.potassium AS potassium,
        chemistry.charttime AS potassium_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.chemistry chemistry
       ON
        chemistry.subject_id = sep_time_hosp.subject_id
        AND chemistry.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_potassium AS (
       SELECT

        subject_id,
        hadm_id,
        sepsis_onset_time,
        potassium_charttime,
        potassium,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(potassium_charttime), MINUTE) /
60.0 - 6.0) AS potassium6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(potassium_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        potassium_data
       WHERE
        potassium IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(potassium_charttime), minute)
between 360 and 719
  ),

  hour_12_potassium AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        potassium_charttime,
        potassium,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(potassium_charttime), MINUTE) /
60.0 - 12.0) AS potassium12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(potassium_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        potassium_data
       WHERE
        potassium IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(potassium_charttime), minute)
between 720 and 1079
  ),

  hour_24_potassium AS (
       SELECT

        subject_id,
        hadm_id,
        sepsis_onset_time,
        potassium_charttime,
        potassium,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(potassium_charttime), MINUTE) /
60.0 - 24.0) AS potassium12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(potassium_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        potassium_data
       WHERE
        potassium IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(potassium_charttime), minute)
between 1440 and 1799
  ),

  baseexcess_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        bg.baseexcess AS baseexcess,
        bg.charttime AS baseexcess_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.bg bg
       ON
        bg.subject_id = sep_time_hosp.subject_id
        AND bg.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_baseexcess AS (
       SELECT
        subject_id,
        hadm_id,

        sepsis_onset_time,
        baseexcess_charttime,
        baseexcess,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(baseexcess_charttime), MINUTE) /
60.0 - 6.0) AS baseexcess6_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(baseexcess_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        baseexcess_data
       WHERE
        baseexcess IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(baseexcess_charttime), minute)
between 360 and 719
  ),

  hour_12_baseexcess AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        baseexcess_charttime,
        baseexcess,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(baseexcess_charttime), MINUTE) /
60.0 - 12.0) AS baseexcess12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(baseexcess_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        baseexcess_data
       WHERE
        baseexcess IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(baseexcess_charttime), minute)
between 720 and 1079
  ),

  hour_24_baseexcess AS (
       SELECT
        subject_id,
        hadm_id,

        sepsis_onset_time,
        baseexcess_charttime,
        baseexcess,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(baseexcess_charttime), MINUTE) /
60.0 - 24.0) AS baseexcess12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(baseexcess_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        baseexcess_data
       WHERE
        baseexcess IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(baseexcess_charttime), minute)
between 1440 and 1799
  ),

sodium_data AS (
       SELECT
        sep_time_hosp.subject_id,
        sep_time_hosp.hadm_id,
        complete_blood_count.sodium AS sodium,
        complete_blood_count.charttime AS sodium_charttime,
        sep_time_hosp.sepsis_onset_time
       FROM
        sep_time_hosp
       LEFT JOIN
        physionet-data.mimiciv_derived.chemistry complete_blood_count
       ON
        complete_blood_count.subject_id = sep_time_hosp.subject_id
        AND complete_blood_count.hadm_id = sep_time_hosp.hadm_id
  ),

  hour_6_sodium AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        sodium_charttime,
        sodium,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(sodium_charttime), MINUTE) /
60.0 - 6.0) AS sodium6_diff,

        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(sodium_charttime), Minute) /60.0 -
6.0)) AS row_num
       FROM
        sodium_data
       WHERE
        sodium IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(sodium_charttime), minute)
between 360 and 719
  ),

  hour_12_sodium AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        sodium_charttime,
        sodium,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(sodium_charttime), MINUTE) /
60.0 - 12.0) AS sodium12_diff,
        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(sodium_charttime), Minute) /60.0 -
12.0)) AS row_num
       FROM
        sodium_data
       WHERE
        sodium IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(sodium_charttime), minute)
between 720 and 1079
  ),

  hour_24_sodium AS (
       SELECT
        subject_id,
        hadm_id,
        sepsis_onset_time,
        sodium_charttime,
        sodium,
        ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(sodium_charttime), MINUTE) /
60.0 - 24.0) AS sodium12_diff,

        ROW_NUMBER() OVER (PARTITION BY subject_id, hadm_id ORDER BY
ABS(TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(sodium_charttime), Minute) /60.0 -
24.0)) AS row_num
       FROM
        sodium_data
       WHERE
        sodium IS NOT NULL
        AND TIMESTAMP_DIFF(sepsis_onset_time, TIMESTAMP(sodium_charttime), minute)
between 1440 and 1799
  ),

  impute_hosp as (
select
  sep_time_hosp.subject_id,
       sep_time_hosp.hadm_id,
       sep_time_hosp.race,
       sep_time_hosp.marital_status,
       sep_time_hosp.insurance,
       sep_time_hosp.gender,
       sep_time_hosp.age,
       sep_time_hosp.admission_location,
       sep_time_hosp.admission_type,
       sep_time_hosp.admittime,
       sep_time_hosp.dischtime,
       sep_time_hosp.los,
       sep_time_hosp.sepsis_onset_time,

  h6_bicarbonate.bicarbonate as bicarbonate_6h,
  h12_bicarbonate.bicarbonate as bicarbonate_12h,
  h24_bicarbonate.bicarbonate as bicarbonate_24h,

  h6_baseexcess.baseexcess as baseexcess_6h,
  h12_baseexcess.baseexcess as baseexcess_12h,

 h24_baseexcess.baseexcess as baseexcess_24h,

h6_bun.bun as bun_6h,
 h12_bun.bun as bun_12h,
 h24_bun.bun as bun_24h,

h6_wbc.wbc as wbc_6h,
 h12_wbc.wbc as wbc_12h,
 h24_wbc.wbc as wbc_24h,

h6_aniongap.aniongap as aniongap_6h,
 h12_aniongap.aniongap as aniongap_12h,
 h24_aniongap.aniongap as aniongap_24h,

 h6_calcium.calcium as calcium_6h,
 h12_calcium.calcium as calcium_12h,
 h24_calcium.calcium as calcium_24h,

 h6_chloride.chloride as chloride_6h,
 h12_chloride.chloride as chloride_12h,
 h24_chloride.chloride as chloride_24h,

h6_creatinine.creatinine as creatinine_6h,
 h12_creatinine.creatinine as creatinine_12h,
 h24_creatinine.creatinine as creatinine_24h,

 h6_sodium.sodium as sodium_6h,

h12_sodium.sodium as sodium_12h,
h24_sodium.sodium as sodium_24h,

h6_hemoglobin.hemoglobin as hemoglobin_6h,
h12_hemoglobin.hemoglobin as hemoglobin_12h,
h24_hemoglobin.hemoglobin as hemoglobin_24h,

h6_hematocrit.hematocrit as hematocrit_6h,
h12_hematocrit.hematocrit as hematocrit_12h,
h24_hematocrit.hematocrit as hematocrit_24h,

 h6_lactate.lactate as lactate_6h,
h12_lactate.lactate as lactate_12h,
h24_lactate.lactate as lactate_24h,

  h6_ph.ph as ph_6h,
h12_ph.ph as ph_12h,
h24_ph.ph as ph_24h,

  h6_pco2.pco2 as pco2_6h,
h12_pco2.pco2 as pco2_12h,
h24_pco2.pco2 as pco2_24h,

h6_platelet.platelet as platelet_6h,
h12_platelet.platelet as platelet_12h,
h24_platelet.platelet as platelet_24h,

 h6_glucose.glucose as glucose_6h,

  h12_glucose.glucose as glucose_12h,
  h24_glucose.glucose as glucose_24h,

  h6_potassium.potassium as potassium_6h,
  h12_potassium.potassium as potassium_12h,
  h24_potassium.potassium as potassium_24h,

  h6_ptt.ptt as ptt_6h,
  h12_ptt.ptt as ptt_12h,
  h24_ptt.ptt as ptt_24h,

  1 as sepsis_label

from
  sep_time_hosp

left join
  (select * from hour_6_sodium where row_num = 1) h6_sodium
on
  sep_time_hosp.subject_id = h6_sodium.subject_id and sep_time_hosp.hadm_id =
h6_sodium.hadm_id
left join
  (select * from hour_12_sodium where row_num = 1) h12_sodium
on
  sep_time_hosp.subject_id = h12_sodium.subject_id and sep_time_hosp.hadm_id =
h12_sodium.hadm_id
left join
  (select * from hour_24_sodium where row_num = 1) h24_sodium
on

  sep_time_hosp.subject_id = h24_sodium.subject_id and sep_time_hosp.hadm_id =
h24_sodium.hadm_id

left join
  (select * from hour_6_glucose where row_num = 1) h6_glucose
on
  sep_time_hosp.subject_id = h6_glucose.subject_id and sep_time_hosp.hadm_id =
h6_glucose.hadm_id
left join
  (select * from hour_12_glucose where row_num = 1) h12_glucose
on
  sep_time_hosp.subject_id = h12_glucose.subject_id and sep_time_hosp.hadm_id =
h12_glucose.hadm_id
left join
  (select * from hour_24_glucose where row_num = 1) h24_glucose
on
  sep_time_hosp.subject_id = h24_glucose.subject_id and sep_time_hosp.hadm_id =
h24_glucose.hadm_id

left join
  (select * from hour_6_potassium where row_num = 1) h6_potassium
on
  sep_time_hosp.subject_id = h6_potassium.subject_id and sep_time_hosp.hadm_id =
h6_potassium.hadm_id
left join
  (select * from hour_12_potassium where row_num = 1) h12_potassium
on
  sep_time_hosp.subject_id = h12_potassium.subject_id and sep_time_hosp.hadm_id =
h12_potassium.hadm_id
left join
  (select * from hour_24_potassium where row_num = 1) h24_potassium
on
  sep_time_hosp.subject_id = h24_potassium.subject_id and sep_time_hosp.hadm_id =
h24_potassium.hadm_id

  left join
  (select * from hour_6_platelet where row_num = 1) h6_platelet
on
  sep_time_hosp.subject_id = h6_platelet.subject_id and sep_time_hosp.hadm_id =
h6_platelet.hadm_id
left join
  (select * from hour_12_platelet where row_num = 1) h12_platelet
on
  sep_time_hosp.subject_id = h12_platelet.subject_id and sep_time_hosp.hadm_id =
h12_platelet.hadm_id
left join
  (select * from hour_24_platelet where row_num = 1) h24_platelet
on
  sep_time_hosp.subject_id = h24_platelet.subject_id and sep_time_hosp.hadm_id =
h24_platelet.hadm_id

left join
  (select * from hour_6_pco2 where row_num = 1) h6_pco2
on
  sep_time_hosp.subject_id = h6_pco2.subject_id and sep_time_hosp.hadm_id =
h6_pco2.hadm_id
left join
  (select * from hour_12_pco2 where row_num = 1) h12_pco2
on
  sep_time_hosp.subject_id = h12_pco2.subject_id and sep_time_hosp.hadm_id =
h12_pco2.hadm_id
left join
  (select * from hour_24_pco2 where row_num = 1) h24_pco2
on
  sep_time_hosp.subject_id = h24_pco2.subject_id and sep_time_hosp.hadm_id =
h24_pco2.hadm_id

left join
  (select * from hour_6_ph where row_num = 1) h6_ph
on
  sep_time_hosp.subject_id = h6_ph.subject_id and sep_time_hosp.hadm_id =
h6_ph.hadm_id
left join
  (select * from hour_12_ph where row_num = 1) h12_ph
on

  sep_time_hosp.subject_id = h12_ph.subject_id and sep_time_hosp.hadm_id =
h12_ph.hadm_id
left join
  (select * from hour_24_ph where row_num = 1) h24_ph
on
  sep_time_hosp.subject_id = h24_ph.subject_id and sep_time_hosp.hadm_id =
h24_ph.hadm_id

left join
  (select * from hour_6_lactate where row_num = 1) h6_lactate
on
  sep_time_hosp.subject_id = h6_lactate.subject_id and sep_time_hosp.hadm_id =
h6_lactate.hadm_id
left join
  (select * from hour_12_lactate where row_num = 1) h12_lactate
on
  sep_time_hosp.subject_id = h12_lactate.subject_id and sep_time_hosp.hadm_id =
h12_lactate.hadm_id
left join
  (select * from hour_24_lactate where row_num = 1) h24_lactate
on
  sep_time_hosp.subject_id = h24_lactate.subject_id and sep_time_hosp.hadm_id =
h24_lactate.hadm_id

left join
  (select * from hour_6_hematocrit where row_num = 1) h6_hematocrit
on
  sep_time_hosp.subject_id = h6_hematocrit.subject_id and sep_time_hosp.hadm_id =
h6_hematocrit.hadm_id
left join
  (select * from hour_12_hematocrit where row_num = 1) h12_hematocrit
on
  sep_time_hosp.subject_id = h12_hematocrit.subject_id and sep_time_hosp.hadm_id =
h12_hematocrit.hadm_id
left join
  (select * from hour_24_hematocrit where row_num = 1) h24_hematocrit
on
  sep_time_hosp.subject_id = h24_hematocrit.subject_id and sep_time_hosp.hadm_id =
h24_hematocrit.hadm_id

  left join
  (select * from hour_6_hemoglobin where row_num = 1) h6_hemoglobin
on
  sep_time_hosp.subject_id = h6_hemoglobin.subject_id and sep_time_hosp.hadm_id =
h6_hemoglobin.hadm_id
left join
  (select * from hour_12_hemoglobin where row_num = 1) h12_hemoglobin
on
  sep_time_hosp.subject_id = h12_hemoglobin.subject_id and sep_time_hosp.hadm_id =
h12_hemoglobin.hadm_id
left join
  (select * from hour_24_hemoglobin where row_num = 1) h24_hemoglobin
on
  sep_time_hosp.subject_id = h24_hemoglobin.subject_id and sep_time_hosp.hadm_id =
h24_hemoglobin.hadm_id

left join
  (select * from hour_6_bicarbonate where row_num = 1) h6_bicarbonate
on
  sep_time_hosp.subject_id = h6_bicarbonate.subject_id and sep_time_hosp.hadm_id =
h6_bicarbonate.hadm_id
left join
  (select * from hour_12_bicarbonate where row_num = 1) h12_bicarbonate
on
  sep_time_hosp.subject_id = h12_bicarbonate.subject_id and sep_time_hosp.hadm_id =
h12_bicarbonate.hadm_id
left join
  (select * from hour_24_bicarbonate where row_num = 1) h24_bicarbonate
on

  sep_time_hosp.subject_id = h24_bicarbonate.subject_id and sep_time_hosp.hadm_id =
h24_bicarbonate.hadm_id

left join
  (select * from hour_6_baseexcess where row_num = 1) h6_baseexcess
on
  sep_time_hosp.subject_id = h6_baseexcess.subject_id and sep_time_hosp.hadm_id =
h6_baseexcess.hadm_id
left join
  (select * from hour_12_baseexcess where row_num = 1) h12_baseexcess
on
  sep_time_hosp.subject_id = h12_baseexcess.subject_id and sep_time_hosp.hadm_id =
h12_baseexcess.hadm_id
left join
  (select * from hour_24_baseexcess where row_num = 1) h24_baseexcess
on
  sep_time_hosp.subject_id = h24_baseexcess.subject_id and sep_time_hosp.hadm_id =
h24_baseexcess.hadm_id

left join
  (select * from hour_6_bun where row_num = 1) h6_bun
on
  sep_time_hosp.subject_id = h6_bun.subject_id and sep_time_hosp.hadm_id =
h6_bun.hadm_id
left join
  (select * from hour_12_bun where row_num = 1) h12_bun
on
  sep_time_hosp.subject_id = h12_bun.subject_id and sep_time_hosp.hadm_id =
h12_bun.hadm_id
left join
  (select * from hour_24_bun where row_num = 1) h24_bun
on
  sep_time_hosp.subject_id = h24_bun.subject_id and sep_time_hosp.hadm_id =
h24_bun.hadm_id

left join
  (select * from hour_6_wbc where row_num = 1) h6_wbc
on
  sep_time_hosp.subject_id = h6_wbc.subject_id and sep_time_hosp.hadm_id =
h6_wbc.hadm_id
left join
  (select * from hour_12_wbc where row_num = 1) h12_wbc
on
  sep_time_hosp.subject_id = h12_wbc.subject_id and sep_time_hosp.hadm_id =
h12_wbc.hadm_id
left join
  (select * from hour_24_wbc where row_num = 1) h24_wbc
on
  sep_time_hosp.subject_id = h24_wbc.subject_id and sep_time_hosp.hadm_id =
h24_wbc.hadm_id

  left join
  (select * from hour_6_aniongap where row_num = 1) h6_aniongap
on
  sep_time_hosp.subject_id = h6_aniongap.subject_id and sep_time_hosp.hadm_id =
h6_aniongap.hadm_id
left join
  (select * from hour_12_aniongap where row_num = 1) h12_aniongap
on
  sep_time_hosp.subject_id = h12_aniongap.subject_id and sep_time_hosp.hadm_id =
h12_aniongap.hadm_id
left join
  (select * from hour_24_aniongap where row_num = 1) h24_aniongap
on
  sep_time_hosp.subject_id = h24_aniongap.subject_id and sep_time_hosp.hadm_id =
h24_aniongap.hadm_id

left join
  (select * from hour_6_calcium where row_num = 1) h6_calcium
on
  sep_time_hosp.subject_id = h6_calcium.subject_id and sep_time_hosp.hadm_id =
h6_calcium.hadm_id
left join
  (select * from hour_12_calcium where row_num = 1) h12_calcium
on
  sep_time_hosp.subject_id = h12_calcium.subject_id and sep_time_hosp.hadm_id =
h12_calcium.hadm_id
left join
  (select * from hour_24_calcium where row_num = 1) h24_calcium
on
  sep_time_hosp.subject_id = h24_calcium.subject_id and sep_time_hosp.hadm_id =
h24_calcium.hadm_id

left join
  (select * from hour_6_chloride where row_num = 1) h6_chloride
on
  sep_time_hosp.subject_id = h6_chloride.subject_id and sep_time_hosp.hadm_id =
h6_chloride.hadm_id
left join
  (select * from hour_12_chloride where row_num = 1) h12_chloride
on
  sep_time_hosp.subject_id = h12_chloride.subject_id and sep_time_hosp.hadm_id =
h12_chloride.hadm_id
left join
  (select * from hour_24_chloride where row_num = 1) h24_chloride
on
  sep_time_hosp.subject_id = h24_chloride.subject_id and sep_time_hosp.hadm_id =
h24_chloride.hadm_id

left join
  (select * from hour_6_creatinine where row_num = 1) h6_creatinine
on
  sep_time_hosp.subject_id = h6_creatinine.subject_id and sep_time_hosp.hadm_id =
h6_creatinine.hadm_id

left join
    (select * from hour_12_creatinine where row_num = 1) h12_creatinine
on
    sep_time_hosp.subject_id = h12_creatinine.subject_id and sep_time_hosp.hadm_id =
h12_creatinine.hadm_id
left join
    (select * from hour_24_creatinine where row_num = 1) h24_creatinine
on
    sep_time_hosp.subject_id = h24_creatinine.subject_id and sep_time_hosp.hadm_id =
h24_creatinine.hadm_id

left join

    (select * from hour_6_ptt where row_num = 1) h6_ptt
on
    sep_time_hosp.subject_id = h6_ptt.subject_id and sep_time_hosp.hadm_id =
h6_ptt.hadm_id
left join
    (select * from hour_12_ptt where row_num = 1) h12_ptt
on
    sep_time_hosp.subject_id = h12_ptt.subject_id and sep_time_hosp.hadm_id =
h12_ptt.hadm_id
left join
    (select * from hour_24_ptt where row_num = 1) h24_ptt
on
    sep_time_hosp.subject_id = h24_ptt.subject_id and sep_time_hosp.hadm_id =
h24_ptt.hadm_id

)

select * from impute_hosp
