# Sponsor Bounceback Journey Analytics

A data analytics case study recreating a real nonprofit CRM project: analysing the **"bounceback" journey** — the multi-touch email/mail/SMS sequence a child-sponsorship charity runs to get supporters to send a birthday card, gift, or donation back to their sponsored child.

> **Note on the data:** this repo is a portfolio recreation. Table structure, business logic, and KPI definitions mirror a real 6-source-system donor-marketing project I worked on; the organisation name and all data/figures here are **synthetic and anonymised** to protect the original employer's confidential data.

---

## 🎯 Business problem

The program runs two parallel journeys and needs to know if they're working:

| Question | Why it matters |
|---|---|
| **Journey optimisation** | Are we sending the right number of touches, in the right order, at the right time? |
| **Offline vs online stream** | Are the right supporters going into each stream, and is one materially outperforming the other? |
| **Dollar-handle asks** | Are we asking supporters for the right amount — and does a higher ask actually raise revenue? |

Goal: identify the journey and ask configuration that produces the **highest engagement and ROI**.

## 🗂️ Data model

Six source systems were consolidated into one validated master dataset:

| Source system | Grain | Key fields |
|---|---|---|
| **Audience** | 1 row per supporter per campaign | stream, warmth segment, dollar-handle ask |
| **Contacted** | 1 row per touchpoint sent | activity (DM/EDM1/EDM2/EDM3/SMS), event date |
| **Response** | 1 row per gift/response | product, amount paid, inbound channel |
| **Demographics** | 1 row per supporter | state, persona segment, value tier |
| **Portal** | 1 row per registration | registered / last login datetime |
| **Child eLetter** | 1 row per letter sent | sponsor→child / child→sponsor flag |

`bounceback_analysis.sql` builds these as tables, then a `vw_Bounceback_Master` view joins and cleans them — standardising inconsistent Y/N/blank flags, casting mismatched date formats, and resolving supporters that don't appear in every source — into one analysis-ready dataset.

## 📊 Dashboard

`dashboard.html` is a self-contained, interactive mock-up (HTML/CSS/Chart.js) of the Power BI report built for stakeholders, structured as four report pages:

1. **Overview** — headline KPIs, revenue trend, stream mix
2. **Journey Funnel** — cumulative response and incremental lift at every touchpoint, offline and online
3. **Stream & Segment** — offline vs online head-to-head, response rate by warmth segment, ask-tier performance
4. **Cost & Engagement** — estimated cost per response, simple ROI, portal/eLetter engagement uplift

It includes working stream/campaign filter chips that cross-filter the KPI cards, and a Power BI–style page-tab bar at the bottom. Open it directly in a browser — no server or build step needed.

### Key insights surfaced

- **Online converts better and faster**: ~26% response rate vs ~19% offline, and responds in ~3 days vs ~9 days — but reaches roughly half as many supporters, so it's a complement to offline reach, not a replacement.
- **Diminishing but positive returns per touch**: the first touch in each journey (DM offline, EDM1 online) drives the majority of responses; later touches still add incremental response, just at a shrinking rate — useful for deciding where a cheaper channel could substitute a later touch.
- **Ask amount trades off rate for size**: response rate falls as the ask increases, but the middle ask tier produces the best *total revenue*, suggesting the top ask tier may be asking too much of some segments.
- **Engagement signals predict response**: supporters registered on the self-service portal or actively exchanging eLetters with their sponsored child respond at roughly 1.8–2× the base rate — a candidate segment for a lighter, lower-cost journey.
- **Email is dramatically cheaper per response** than direct mail once print and postage are factored in, even though DM still drives more absolute volume.

## 🛠️ Approach & tools

- **SQL** (T-SQL): schema design, joining and cleaning six source extracts into one master view, and all KPI/aggregation queries behind the dashboard
- **DAX** (`bounceback_measures.dax`): the Power BI semantic-model layer — response rate, cumulative/incremental journey funnel, segment and ask-tier performance, cost-per-response and ROI, and portal/eLetter engagement uplift, all written as measures against a star-schema model (see the header of that file for the assumed table/relationship layout)
- **Python (pandas / scipy)**: profiling and validating the cleaned extract, and running t-tests, chi-square, and ANOVA to confirm which segment/ask-tier differences were statistically significant before reporting them
- **Power BI**: original stakeholder-facing dashboard (recreated here in HTML/Chart.js for GitHub portability)

## 📁 Repo contents

```
├── README.md                 ← you are here
├── dashboard.html             ← interactive mock dashboard (open in any browser)
├── bounceback_analysis.sql    ← schema, sample data, cleaning logic, analysis queries
└── bounceback_measures.dax    ← Power BI DAX measures for every KPI on the dashboard
```

## ▶️ How to view

- **Dashboard**: download `dashboard.html` and open it in any browser, or enable GitHub Pages on this repo and link straight to it.
- **SQL**: `bounceback_analysis.sql` runs on SQL Server (T-SQL syntax) and is commented section-by-section — schema → sample data → master view → analysis queries.
- **DAX**: `bounceback_measures.dax` isn't runnable standalone (DAX only executes inside a Power BI/Analysis Services model) — paste individual measures into Power BI's measure editor against a model matching the table layout described in the file header, or read it as a reference for how each KPI is defined.

---

*Built as a portfolio recreation of a Data Analyst internship project, World Vision Australia (Jan–Jun 2025).*
