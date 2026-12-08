# From Invoices to Insights: RFM Segmentation and HMM-Based Churn Detection for a Large Retailer

## Overview

<img src="images/crm.webp" width="500" align="left" style="margin-right: 20px" />

**Not all customers are equal, and not all of them stay.** Knowing customers'behaviour is the foundation of an effective CRM. Spotting the ones at risk of leaving before they are gone is crucial, but churn may not have an explicit definition. This project turns retailer's invoices into insight through RFM analysis to segment customers, and Hidden Markov Models to study churn.

**Key findings.** RFM segmentation shows that the **most loyal segments** (Champions, Loyal, Cannot Loose) are also those with the **highest share of private labels** in their basket. The HMM-based churn analysis adds that, among low and average customers, a higher PL share is associated with **moving up or staying put rather than dropping**, making PL a candidate lever for retention.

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

## RFM customer segmentation

RFM analysis segments customers along the following three behavioral dimensions so that targeted initiatives can be designed for each segment:

- **Recency (R):** time elapsed since the customer's last purchase, measured from a reference date **set to the last one in the dataset (31-12-2021)**. It is Low for customers who last came a week or more before, Medium for about half a week before, and High for at most the day before.
- **Frequency (F):** number of distinct tickets associated with each customer. It is Low for customers buying less than once a week, Medium once a week on average, and High twice a week or more.
- **Monetary (M):** `gross_sales` were preferred to net sales to better represent the willingness to pay of each customer. 

<div align="center">

| Variable      | p10 | p20 | p30   | p40   | p50 | p60   | p70   | p80   | p90 |
|:--------------|:---:|:---:|:-----:|:-----:|:---:|:-----:|:-----:|:-----:|:---:|
| **Recency (days)**   |0   |0  |0     |1   |2   |3   |7     |9    |13  |
| **Frequency (times)** |16   |30   |42   |52     |64   |78    |96   |121     |167  |
| **Monetary (€)**  |493   |965   |1475   |1972     |2517  |3165     |3940     |4977   |6704   |

_Percentile distribution of Recency, Frequency and Monetary across customers to derive the appropriate thresholds for Low, Medium, High levels_

</div>

The previously defined levels for R, F, M, variables allow to conceptualize some customer clusters (illustrated in the table below) based on the combination of them. In this study, Recency and Frequency were assigned a higher importance.
<div align="center">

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

_Customer clusters based on the combination of R, F, M variable levels_

</div>

Before applying RFM, **116 single buyers** were identified and set apart. Since they have only one purchase, no inter-purchase time can be computed, so they cannot be meaningfully described by the RFM variables and are excluded from the segmentation.
- Concentrated in February and mainly July and December, which suggests they **may be vacationers or customers from outside the area**.
- No pattern emerges by store type, and **no e-commerce single buyers** were found, which would otherwise have signaled retention issues on this minor channel.

<div align="center">

| Month    | Share of single buyers (%) | Average gross sales (€) |
|:--------:|:--------------------------:|:-----------------------:|
| February | 4.3                         | 32.7                      |
| July     | 19.8                         | 57.0                      |
| December | 75.9                         | 58.8                      |

_Distribution of single buyers by month of their only visit, with average gross sales of each month_

</div>

With single buyers set aside, RFM was applied to the remaining customers. The main evidence on their weight in terms of customer base, gross sales and PL purchases is summarized below.

- **Champions vs Bad:** the two largest segments by share of customers, but with very different weight. Champions generate most of the revenue and show the strongest appreciation for PL products, while Bad contributes marginally.
- **Opportunity on Bad:** the gap could be narrowed by pushing offers on fresh items, increasing their frequency and monetary value and leveraging the interest they already have in PL products.
- **Loyal and Cannot Loose:** despite their limited share of the customer base, they **remain high on PL**, highlighting the role PL can play in customer loyalty.

<div align="center">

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

_RFM segmentation results and characterization_

</div>

## Churn detection

The dataset provides no explicit churn label, and no univocal definition can be applied to historical data: a customer who stops buying may simply be in a long pause. Churn is therefore treated as a **latent** condition, inferred from how purchasing behavior evolves over time rather than observed directly.

> A **Hidden Markov Model (HMM)** assumes that, in each month, every customer is in one of a few **unobserved states**, which generate the data we can actually see (here, spending and number of purchases). The model estimates the probability of starting in each state, the **transition matrix** (the probability of moving from one state to another from one month to the next) and the distribution of the observables within each state. Following customers through these states makes it possible to spot those drifting toward low-value behavior before they are actually gone.

The following points synthesize the decisions made to model the phenomenon as a HMM:
- **Eligible customers:** to track dynamics reliably, only customers with at least nine months of presence in the dataset (first purchase no later than April 2021) and at least six transactions were included, for a final dataset of 20737 unique customers.
- **Observables:** monthly Log_Monetary, modeled as a Gaussian variable (originally hardly skewed), and Frequency, modeled as a Poisson variable (skewed and discrete).
- **Number of states:** a model including three states was retained, as it achieved lower AIC and BIC and fostered interpretability by better separating average customers from "bad" ones.

<p align="center">
  <img src="images/log_monetary.png" alt="Fig. 1" width="38%">
  <img src="images/frequency.png" alt="Fig. 2" width="52%">
  <br>
  <i>Distributions of log_monetary (left) and frequency (right) by month</i>
</p>

### Behavioral states and customer profiles

The three states, interpreted from their estimated profiles, are:

- **State 1 or low-value customers:** low spending and frequency
- **State 2 or average customers:** moderate spending and frequency
- **State 3 or top-performing customers:** high spending and frequency

<div align="center">
<table>
<tr>
<td valign="top" align="center">
<table align="center">
<tr><th></th><th>State 1</th><th>State 2</th><th>State 3</th></tr>
<tr><td><b>Initial probabilities</b></td><td align="center">21.6%</td><td align="center">55.8%</td><td align="center">22.7%</td></tr>
<tr><td><b>From State 1</b></td><td align="center">83.5%</td><td align="center">15.8%</td><td align="center">0.8%</td></tr>
<tr><td><b>From State 2</b></td><td align="center">5.4%</td><td align="center">91.9%</td><td align="center">2.6%</td></tr>
<tr><td><b>From State 3</b></td><td align="center">0.6%</td><td align="center">4.7%</td><td align="center">94.7%</td></tr>
</table>
<p align="center"><i>Initial state probabilities and transition matrix</i></p>
</td>
<td valign="top" align="center">
<table align="center">
<tr><th></th><th>Monetary</th><th>Frequency</th></tr>
<tr><td><b>State 1</b> </td><td align="center">14.75</td><td align="center">1.54</td></tr>
<tr><td><b>State 2</b> </td><td align="center">176.33</td><td align="center">5.80</td></tr>
<tr><td><b>State 3</b> </td><td align="center">326.34</td><td align="center">14.98</td></tr>
</table>
<p align="center"><i>Average monthly spending (€) and number of transactions of customers in each state</i></p>
</td>
</tr>
</table>
</div>

- Initial probabilities indicate that most customers start in State 2 (55.8%)
- Transition matrix reveals high stability across all states, particularly for State 3 (94.7%)
- Transitions are more common from State 1 to State 2 (15.8% ), or viceversa (5.4%)

Generating the posterior probabilities of belonging to each state over time, customers were grouped into four behaviors:

- **Churners:** the probability of belonging to State 1 increases steadily over time, with July and October as critical periods for the transition to a lower state (1393 customers)
- **Irregular customers:** fluctuate between States 1 and 2 or States 2 and 3. They often start in the lower states and increasingly move toward State 2, suggesting **room to build loyalty** (2021 customers)
- **Regular High:** low probability of State 1 throughout the year, with slight increases at the beginning of the year and in summer that do not signal churn. They have the **highest share of PL items in their basket** (15235 customers)
- **Regular Low:** stable probability of State 1, with occasional increases in State 2 at the end of the year. They have the **lowest share of PL items** (2089 customers)

### Impact of PL on transitions

Using the prior selected HMM, the share of PL items in the basket `PL_perc` was **included as a covariate** of the transition matrix, estimating a transition model for each starting state to see how PL affects the way customers move between states.

<p align="center">
  <img src="images/PL_transition.png" alt="Fig. 1" width="50%">
</p>

- **From State 1:** a higher `PL_perc` favors the move to State 2, but reduces the probability of jumping directly to State 3
- **From State 2:** a higher `PL_perc` increases the chance of staying in State 2 or reaching State 3, and reduces the chance of falling to State 1. Moving `PL_perc` from 0 to 1, the probability of reaching State 3 rises by a few points, while the downgrade to State 1 drops by about 10 points, in favor of **stability in State 2**
- **From State 3:** a higher `PL_perc` favors either stability or a move to a lower state

## Key Findings

- **Loyalty and PL correlation:** RFM segmentation process effectively highlights the association between most loyal classes (Champions, Loyal, Cannot Loose) and PL percentage over their basket
- **Largest opportunity:** Bad customers are still numerous and their PL share is not far from the highest value, so encouraging them to visit the retailer more often could substantially raise the overall value brought by customers
- **Focus on Irregular customers:** studying them can identify those with loyalty potential, so that targeted actions can stabilize their behavior.
- **PL as a stabilizing lever:** among low and average customers, a higher PL share is associated with moving up or staying put rather than dropping, making PL a candidate lever for retention

## Limitations and Next Steps

- **Missing demographics:** the dataset contains no demographic variables on customers, which could help define subgroups, uncover subtler patterns, justify and prioritize managerial actions
- **Limited time frame:** a multi-year horizon would strengthen the reliability of the models and the precision of the insights
- **Dataset-dependent HMM rules:** the rules used to set up the HMM and define the groups emerged from posterior probabilities are depend on the dataset. Studying different datasets and customer bases could lead to a more general set of practices
