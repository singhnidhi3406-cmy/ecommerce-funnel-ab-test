# E-Commerce Funnel & A/B Test Analysis

- **Kaggle Notebook:** https://www.kaggle.com/code/assignment3406/rees46-funnel-analysis
- **Interactive Dashboard:** https://datastudio.google.com/reporting/15b8ddb2-9999-4693-975a-1a0a07ec9802

## Project Overview
This repository contains an end-to-end product analytics case study analyzing user behavior across an e-commerce conversion funnel (REES46 dataset) and designing a statistically powered A/B test to reduce drop-offs and improve checkout conversion.

## Repository Contents
- `rees46-funnel-analysis.ipynb` — Exploratory data analysis, funnel conversion calculations, and user segmentation in Python.
- `project_queries.sql` — SQL queries used to extract funnel stages, calculate drop-off rates, and segment user cohorts.
- `sample_size.py` — Statistical power analysis script to determine required sample size and test duration for the A/B experiment.
- `funnel (1).csv` — Aggregated conversion metrics across each stage of the purchase funnel.
- `segments (3).csv` — User segment breakdown highlighting high-friction cohorts.
- `test_plan (2).csv` — Structured A/B experiment design, target metrics, guardrails, and rollout parameters.

## Key Methodology
1. **Funnel & Drop-Off Analysis:** Mapped user progression from product view to cart and purchase to identify the steepest conversion bottlenecks.
2. **Cohort Segmentation:** Isolated behavioral differences across user segments to pinpoint where targeted interventions yield the highest lift.
3. **Experiment Sizing:** Calculated baseline conversion rates, minimum detectable effect (MDE), and required sample sizes to ensure statistical validity.
