# End-to-End Clinical Trial SAS Programming Portfolio

**STUDY01 | Simulated 24-week type 2 diabetes study**

![SAS](https://img.shields.io/badge/SAS-9.4-0078B8) ![Data](https://img.shields.io/badge/Data-Synthetic-lightgrey) ![Standards](https://img.shields.io/badge/Standards-CDISC--aligned-167D8D)

## Table of Contents

- [Project Overview](#project-overview)
- [Study Design](#study-design)
- [Programming Workflow](#programming-workflow)
  - [SDTM Domains](#sdtm-domains)
  - [ADaM Datasets](#adam-datasets)
- [Statistical Methods](#statistical-methods)
- [Selected Simulated Results](#selected-simulated-results)
- [Tables, Listings and Figures](#tables-listings-and-figures)
- [Featured Figures](#featured-figures)
- [Repository Structure](#repository-structure)
- [Study Documentation](#study-documentation)
- [Shared Programming Utilities](#shared-programming-utilities)
- [Reproducing the Project](#reproducing-the-project)
- [Technical Skills Demonstrated](#technical-skills-demonstrated)
- [Scope and Limitations](#scope-and-limitations)

## Project overview

An independent clinical statistical programming portfolio demonstrating the complete SAS 9.4 workflow from synthetic raw data to CDISC-aligned SDTM and ADaM datasets, statistical analysis, and clinical tables, listings and figures (TLFs).

**25 SAS programs | 16 generated datasets | 10 TLF outputs | 2 study documents**

## Study design

| Characteristic | Description |
|---|---|
| Study ID | STUDY01 |
| Design | Simulated randomized, two-arm, parallel-group, placebo-controlled study |
| Population | 100 subjects (50 per arm) |
| Treatment | Drug A 10 mg orally once daily vs. placebo |
| Duration | 24 weeks |
| Visits | Baseline, Weeks 4, 8, 12, 18 and 24 |
| Disposition | 90 completed; 10 withdrew |
| Primary endpoint | Week 24 HbA1c adjusted for baseline HbA1c |
| Additional assessments | HbA1c over time, baseline fasting glucose, adverse events and SBP |

## Programming workflow

```mermaid
flowchart LR
    A[Setup and master driver] --> B[Raw: 6 datasets]
    B --> C[SDTM: 6 domains]
    C --> D[ADaM: 4 datasets]
    D --> E[4 tables]
    D --> F[2 listings]
    D --> G[4 figures]
```

### SDTM domains

| Domain | Primary source | Description |
|---|---|---|
| DM | RAW_DM | Demographics |
| DS | RAW_DS | Disposition |
| EX | RAW_EX | Exposure |
| AE | RAW_AE | Adverse events |
| LB | RAW_LB | Laboratory tests |
| VS | RAW_VS | Vital signs |

### ADaM datasets

| Dataset | Purpose |
|---|---|
| ADSL | Subject-level treatment, demographics, dates and population flags |
| ADAE | Adverse event analysis and treatment-emergent/occurrence flags |
| ADLB | Laboratory analysis, baseline and change from baseline |
| ADVS | Vital signs analysis, including SBP change from baseline |

## Statistical methods

- ITT population: 100 randomized subjects; efficacy is conceptually based on planned treatment. Planned and actual treatment coincide in this simulation.
- Safety population: 100 subjects, grouped by actual treatment.
- Primary efficacy: ANCOVA using PROC GLM, with Week 24 HbA1c as response, treatment as categorical effect and baseline HbA1c as covariate.
- Missing data: observed-case analysis of 89 evaluable ITT subjects (44 Drug A, 45 placebo), without imputation.
- Safety: distinct-subject TEAE incidence by SOC and PT, TEAE and SAE listings, and descriptive SBP trends.
- Longitudinal summaries: observed mean changes from baseline with standard errors.

## Selected simulated results

| Measure | Drug A | Placebo |
|---|---:|---:|
| Week 24 evaluable subjects | 44 | 45 |
| Mean HbA1c change (percentage points) | -1.134 | -0.230 |
| Adjusted Week 24 HbA1c LSMean (%) | 7.654 | 8.557 |
| Subjects with at least one TEAE | 30/50 (60%) | 36/50 (72%) |

Adjusted treatment difference (Drug A minus placebo): **-0.9033 percentage points** (95% CI: -0.9775 to -0.8290; nominal p < 0.0001). These are synthetic results, not clinical evidence.

## Tables, listings and figures

| ID | Deliverable | Output |
|---|---|---|
| T01 | Demographic summary | [View PDF](output/Table01_Demographic.pdf) |
| T02 | Baseline disease characteristics | [View PDF](output/Table02_Baseline_Disease.pdf) |
| T03 | TEAEs by SOC and PT | [View PDF](output/Table03_teae_soc_pt.pdf) |
| T04 | Primary efficacy: Week 24 HbA1c ANCOVA | [View PDF](output/Table04_Primary_Efficacy.pdf) |
| L01 | Treatment-emergent adverse events | [View PDF](output/listing01_teae.pdf) |
| L02 | Serious adverse events | [View PDF](output/listing02_sae.pdf) |
| F01 | Mean change from baseline in HbA1c | [View PNG](output/figure01_hba1c_over_time.png) |
| F02 | ANCOVA-adjusted treatment difference | [View PNG](output/figure02_hba1c_ancova.png) |
| F03 | TEAEs by preferred term | [View PNG](output/figure03_teae_by_pt.png) |
| F04 | Mean change from baseline in SBP | [View PNG](output/figure04_sysbp_over_time.png) |

## Featured figures

### Figure 1. Mean change from baseline in HbA1c

![Mean change from baseline in HbA1c](output/figure01_hba1c_over_time.png)

### Figure 2. ANCOVA-adjusted treatment difference

![ANCOVA-adjusted treatment difference](output/figure02_hba1c_ancova.png)

### Figure 3. TEAEs by preferred term

![TEAEs by preferred term](output/figure03_teae_by_pt.png)

### Figure 4. Mean change from baseline in SBP

![Mean change from baseline in SBP](output/figure04_sysbp_over_time.png)

## Repository structure

```text
Clinical_Project/
├── setup.sas
├── run_all.sas
├── macros/
│   ├── formats.sas
│   └── udf_macro.sas
├── raw_data/
│   └── create_raw_data.sas
├── sdtm/
│   ├── dm.sas
│   ├── ds.sas
│   ├── ex.sas
│   ├── ae.sas
│   ├── lb.sas
│   └── vs.sas
├── adam/
│   ├── adsl.sas
│   ├── adae.sas
│   ├── adlb.sas
│   └── advs.sas
├── tables/
│   ├── table01_demog.sas
│   ├── table02_baseline.sas
│   ├── table03_teae_soc_pt.sas
│   └── table04_primary_efficacy.sas
├── listings/
│   ├── listing01_teae.sas
│   └── listing02_sae.sas
├── figures/
│   ├── fig01_hba1c_over_time.sas
│   ├── fig02_hba1c_ancova.sas
│   ├── fig03_teae_by_pt.sas
│   └── fig04_sysbp_over_time.sas
├── output/
│   ├── Table01_Demographic.pdf
│   ├── Table02_Baseline_Disease.pdf
│   ├── Table03_teae_soc_pt.pdf
│   ├── Table04_Primary_Efficacy.pdf
│   ├── listing01_teae.pdf
│   ├── listing02_sae.pdf
│   ├── figure01_hba1c_over_time.png
│   ├── figure02_hba1c_ancova.png
│   ├── figure03_teae_by_pt.png
│   └── figure04_sysbp_over_time.png
├── docs/
│   ├── Study_Protocol_Summary.pdf
│   └── Statistical_Analysis_Plan.pdf
└── README.md
```

## Study documentation

- [Study Protocol Summary](docs/Study_Protocol_Summary.pdf)
- [Statistical Analysis Plan](docs/Statistical_Analysis_Plan.pdf)

Both documents are retrospective educational descriptions of the implemented study.

## Shared programming utilities

| Program | Purpose |
|---|---|
| `setup.sas` | Centralized project paths, library assignments and utility initialization |
| `run_all.sas` | Master driver for the complete clinical programming workflow |
| `macros/formats.sas` | Reusable formats for sex, race, treatment arms and analysis visits |
| `macros/udf_macro.sas` | `prepare_teae_report`: one macro with four keyword parameters, standardizing overall, SOC and PT reporting rows and n (%) display |

## Reproducing the project

Developed in SAS 9.4 using SAS Studio / SAS OnDemand for Academics.

1. Clone or download the repository and place it in an accessible SAS environment.
2. Configure the project root and library/output paths in `setup.sas`. Ensure the target directories exist and are writable.
3. Open `run_all.sas` in SAS Studio, confirm its setup include path, and submit the master driver.
4. The execution order is raw data generation, SDTM (in the dependency order specified by the master driver), ADaM (ADSL first), then tables, listings and figures.
5. Review SAS logs, generated datasets and TLFs against the published outputs.

The author reports successful end-to-end execution in SAS Studio, including log review and regeneration of all 16 datasets and 10 TLFs.

Generated SAS datasets are intentionally excluded from version control. The source programs regenerate six raw, six SDTM and four ADaM datasets. The repository includes the final rendered outputs for convenient review.

## Technical skills demonstrated

| Area | Skills |
|---|---|
| SAS programming | DATA step, PROC SQL, PROC FORMAT, keyword-parameter macros, conditional macro processing, centralized configuration and orchestration |
| Clinical standards | SDTM, ADaM, population flags, analysis derivations and traceability |
| Statistical analysis | PROC FREQ, PROC MEANS, PROC GLM, ANCOVA, LSMeans and confidence intervals |
| Reporting | PROC REPORT, PROC SGPLOT, ODS PDF and PNG graphics |
| Quality control | Record counts, key uniqueness, dates, baseline flags, denominators and statistical reconciliation |

## Scope and limitations

All data are synthetic; no real participants or confidential clinical information are included. This portfolio demonstrates CDISC-aligned concepts, not formal regulatory validation or submission readiness. The primary analysis is observed-case within ITT, not a full ITT estimand analysis. Missing-data sensitivity analyses are outside scope. The SAS programs are the authoritative implementation.
