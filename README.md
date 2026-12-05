# From Invoices to Insights: RFM Segmentation and HMM-Based Churn Detection for a Large Retailer

## Overview

<img src="crm.webp" width="300" align="left" style="margin-right: 20px" />

**Not all customers are equal, and not all of them stay.** Knowing how different groups of customers actually buy is the foundation of an effective CRM, since it makes targeted initiatives possible. Spotting customers at risk of leaving before they are gone is crucial, but churn may not have an explicit definition. This project turns retailer's invoices into insight in two steps: RFM analysis to segment customers, and Hidden Markov Models to detect churn when no label is available.

**Key findings** Add key findings

<br clear="left"/>

## Key Challenges

- **Thresholds and outliers:** defining sensible cut-offs for Recency, Frequency and Monetary variables, and a threshold for outliers in gross sales, so that extreme values do not distort the segments
- **Single buyers:** questioning customers with a single purchase and excluding them from the clustering
- **HMM setup:** choosing appropriate distributions and number of states, and defining rules to classify customers from their state patterns over time.

## Database Inspection and Assumptions

> **Data availability.** The dataset used in this project is covered by a non-disclosure agreement and cannot be shared. The repository therefore includes only the methodology, code structure, and aggregated results and visualizations. All outputs are presented so as not to expose any confidential information.

The dataset consists of ticket-level records, where each row is a single purchase made by one of 24999 customers in a given store of a retailer between Jan 1st and December 31st of the same year. An illustrative sample with fictitious values is shown below.

| ticket_id | id_customer | date       | store_id | store_type | PL_gross_sales | net_sales | gross_sales | number_items_other | number_item_PL |
|----------:|------------:|:-----------|---------:|:-----------|---------------:|----------:|------------:|-------------------:|---------------:|
| 1000412   | 30458       | 2021-11-05 | 1042     | superstore | 0.00           | 18.50     | 18.50       | 3                  | 0              |
| 1000415   | 30461       | 2021-11-05 | 1107     | iperstore | 9.35           | 41.20     | 47.65       | 11                 | 6              |
| 1000419   | 30467       | 2021-11-06 | 1042     | e-commerce | 12.10          | 63.75     | 72.40       | 14                 | 5              |

- `store_type` is a categoric variable including: superstore, iperstore, e-commerce
- `gross_sales` and `net_sales` refers to the total transaction, the second assumed to account for discounts at the check. Both are expressed in €
- `PL_gross_sales` represents the portion of total sales constituted by Private Labels, i.e. brands owned by a retailer that outsources production and sells the products exclusively under its own name. Expressed in €
- `number_items_other` represents the number of item in the transactions that are not PL

The following assumptions have been made in order to face the complexity of data:
- **Data formatting inconsistency**: some records reported `net_sales` much lower than `gross_sales` with only change in decimal points (e.g. 12.99 and 1299). This type of inconsistency was assumed to be attributable to an erroneous extraction process or data typing, therefore a custom function `adjust_gross_sales` has been designed to align `gross sales` to `net_sales` verifying two constraints: `net_sales` < `gross_sales` and `PL_gross_sales` < `gross_sales`
- **Low sales transactions**: records reporting `gross_sales` < 0.10 have not been removed in absence of additional information about the items in the transaction. In this regard, these transactions accounting for 0.1% of the dataset and holding such a low monetary value are not likely to represent a danger for future algorithm implementation.

An Exploratory Data Analysis (EDA) revealed further anomalies that resulted in data cleaning actions:
- **Gross sales outliers**: Some values of `gross_sales` persisted beyond the 99th percentile (197€), so a range of thresholds (from 197€ to 4,000€, by 10€) was tested on single-ticket gross sales, counting for each the unique customers associated with tickets above it. All customers with at least one ticket above the derivative stabilization point were removed entirely to keep the RFM classification consistent: 78 customers, which also takes care of outliers in net sales.

<p align="center">
  <img src="images/customers_thresholds.png" alt="Fig. 1" width="45%">
  <img src="images/derivative_thresholds.png" alt="Fig. 2" width="45%">
</p>

- **Discount Outliers**: To detect excessive discounts, the dataset was aggregated by customer and month, summing sales and discounted amounts, and the percentage discount over total sales was computed for each customer-month. Percentiles from the 95th to the 99th were then evaluated, and discounts above the 99th percentile were reputed unreasonably high. As before, the associated 2,375 unique customers were excluded from the analysis entirely.
<div align="center">

| p95   | p96   | p97   | p98   | p99   |
|:-----:|:-----:|:-----:|:-----:|:-----:|
| 0.468 | 0.502 | 0.548 | 0.628 | 0.843 |

_Percentiles of monthly percentage discount, expressed as a share of gross sales_
</div>

## Analysis

### RFM customer segmentation

- briefly explain RFM variables and methods
- show thresholds for RFM variables and the clusters definition according to the levels of RFM

| Cluster              | Recency (R)                  | Frequency (F)                | Monetary (M)                 |
|:---------------------|:----------------------------:|:----------------------------:|:----------------------------:|
| **Champions**        | H<br>H<br>H                  | H<br>H<br>M                  | H<br>M<br>H                  |
| **Loyal**            | M<br>M<br>M                  | H<br>H<br>M                  | H<br>M<br>H                  |
| **Cannot Lose**     | L<br>L<br>L<br>L             | M<br>H<br>H<br>H             | H<br>H<br>M<br>L             |
| **Potential Loyalist** | H<br>H<br>H<br>H           | M<br>M<br>L<br>H             | M<br>L<br>M<br>L             |
| **As New**           | H<br>H<br>M                  | L<br>L<br>H                  | L<br>H<br>L                  |
| **To Reactivate**    | M<br>M                       | L<br>L                       | H<br>M                       |
| **Search for Attention** | M<br>M                   | M<br>M                       | M<br>L                       |
| **About to Sleep**   | L<br>L<br>L                  | L<br>M<br>L                  | M<br>M<br>H                  |
| **Bad**              | M<br>L<br>L                  | L<br>M<br>L                  | L<br>L<br>L                  |

- show and discuss single buyers
- show and discuss clusters report (incidence of PL)

| Cluster | Customer % | Gross Sales % | PL Gross % |
|:--------|----------------:|--------------:|-----------:|
| **Champions**      | **26.1**        | **45.7**      | **29.1**   |
| **Bad**       | **20.9**        | **4.3**      | **24.1**   |
| **Potential Loyalist**       | 17.7            | 14.0          | 27.7       |
| **About to Sleep**       | 13.1            | 11.3          | 26.9       |
| **Searching for Attention**      | 6.3            | 4.9          | 27.7       |
| **Loyal**       | **5.4**            | **9.1**          | **28.9**   |
| **Cannot Lose**      | **5.4**            | **8.5**          | **28.7**   |
| **New**      | 3.8            | 1.1          | 26.3       |
| **To Reactivate**     | 1.3            | 1.1          | 25.3       |

- discuss regularity

### Churn detection

## Key Findings

## Limitations and Next Steps
