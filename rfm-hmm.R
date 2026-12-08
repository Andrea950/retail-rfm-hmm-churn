#### DATASET B ####

#### LIBRARIES ####

library(dplyr)
library(patchwork)
library(ggplot2)
library(tidyverse)
library(depmixS4)
library(tidyr)
#### READING DATA ####

# Original data
df_b = read.csv("Dataset_CRM_TypeB.csv")

# Read and skip to line 290
dataB_cleaned <- read.csv("datasetB_cleaned.csv")

# Read and skip to line 396
tickets <- read.csv("tickets_data.csv")

# Read and skip to line 742
rfm_analysis <- read.csv("rfm_data.csv")

#### DF_B INSPECTION ####

str(df_b)

# Check NA number in each column
colSums(is.na(df_b)) # No NAs

# It does not check the NULL we see because they're in strig format

# Check levels of store_type
unique(df_b$store_type)

table(df_b$store_type)

unique(df_b$store_id)

sum(unique(df_b$store_id))

# Before plotting statistical information about sales we need to work on the formats

# Check occurrence of NULL in PL columns
table(df_b$PL_gross_sales == "NULL") # 353544
table(df_b$number_item_PL == "NULL") # 353544
table(df_b$net_sales == "NULL") # False
table(df_b$gross_sales == "NULL") # False
table(df_b$number_items_other == "NULL") # 47813

# Exactly same number in first two columns
# Assume it is to signal that there's no sale of PL in that order

#### DF_B CLEAN ####

# Replace "NULL" with "0"
df_b$PL_gross_sales <- gsub("NULL", "0", df_b$PL_gross_sales)
df_b$number_item_PL <- gsub("NULL", "0", df_b$number_item_PL)
df_b$number_items_other <- gsub("NULL", "0", df_b$number_items_other)

# Replace commas with dots in PL_gross sales
df_b$PL_gross_sales <- gsub(",", ".", df_b$PL_gross_sales)

# Convert the column to numeric
df_b$PL_gross_sales <- as.numeric(df_b$PL_gross_sales)
df_b$number_item_PL <- as.numeric(df_b$number_item_PL)
df_b$number_items_other <- as.numeric(df_b$number_items_other)
df_b$gross_sales <- as.numeric(df_b$gross_sales)

str(df_b)

# Then, the issue is about gross_sales column
# The transaltion into int type has probably removed the decimal points
# Sometimes eliminating the last 0

# You can see it when PL sales and quantity is 0 and you have f.i. net sales 12.99 and gross sales 1299
# Same when you do not have quantity_other gross sales is the same as PL_gross sales, but with the comma shifted

# Find a way to fix gross_sales respecting the constraints
# 1. Net_sales <= Gross Sales
# 2. PL_gross_sales <= Gross_Sales

# Concept: divide gross_sales by 100
# If constraints are violated, start re-multipliying (maybe fault of some 0 elimination in last decimal digit)

# Define the function
adjust_gross_sales <- function(gross_sales, net_sales, pl_gross_sales) {
  # Start by dividing gross_sales by 100
  gross_sales <- gross_sales / 100
  
  # While constraints are violated, multiply by 10
  while (gross_sales < net_sales || gross_sales < pl_gross_sales) {
    gross_sales <- gross_sales * 10
  }
  
  return(gross_sales)
}

# Apply the function row-wise
data <- df_b %>%
  rowwise() %>%
  mutate(
    gross_sales = adjust_gross_sales(gross_sales, net_sales, PL_gross_sales)
  ) %>%
  ungroup()

# Check conditions
sum((data$PL_gross_sales != 0)
    & (data$number_items_other == 0)
    & (data$net_sales > data$PL_gross_sales)) # ok

sum(data$gross_sales < data$net_sales) # ok
sum(data$gross_sales < data$PL_gross_sales) #ok

#### DF_B EDA ####

# 1. Distribution of gross_sales vs net_sales

summary(data$gross_sales) # Clearly too high maximum
summary(data$net_sales)

# Calculate 95-99 percentile by frequency and monetary
percentiles <- data %>%
  summarise(
    p95_gross_sales= quantile(gross_sales, 0.95),
    p96_gross_sales= quantile(gross_sales, 0.96),
    p97_gross_sales= quantile(gross_sales, 0.97),
    p98_gross_sales= quantile(gross_sales, 0.98),
    p99_gross_sales= quantile(gross_sales, 0.99),
  )

# No anomalies, but for sure there are a couple of outliers

##### OUTLIERS REMOVAL (SALES) #####

# Threshold generation (from 99-th percentile of 197 to 4000)
thresholds <- seq(from = 197, to = 4000, by = 10)

#Compute number of unique clients whose gross_sales is above the threshold
customers <- numeric(length(thresholds))  
for (i in seq_along(thresholds)) {
  customers[i] <- length(unique(data$id_customer[data$gross_sales > thresholds[i]]))
}

#Plot of yhe way in which the number of unique clients decreases while the threshold increases
plot(thresholds, customers, type = "l", 
     main = "Unique Customers by threshold", 
     xlab = "Gross_Sales Thresholds", 
     ylab = "Unique customers")


# Use of derivative to find a point where the slope of the curve stops to significantly decrease
deriv <- diff(customers)
plot(thresholds[-1], deriv, type = "l", 
     main = "Derivative Curve", 
     xlab = "Thresholds", 
     ylab = "Deriv(Delta Clients)")

#Deriv last significative value = -11 
#Find the point in which the slope reaches this value
sloped_points <- which(abs(deriv) >= 11)  
last_slope_point <- thresholds[sloped_points[length(sloped_points)]] #last significative threshold
last_slope_point #597
abline(v = last_slope_point, col = "red", lty = 2)

last_slope_point <- thresholds[sloped_points[length(sloped_points)]]  #597

#Isolate and remove clients with gross_value over the last_slope_point value(597)
outlier_ids <- unique(data$id_customer[data$gross_sales > last_slope_point])
num_outliers <- length(outlier_ids)
num_outliers#78
length(unique(data$id_customer)) #24999
#Removing all the transactions related to customers that have at least an extreem value means removing 78 customer

# Outlier removal
filtered_data=data_clean <- subset(data, !(id_customer %in% outlier_ids))

summary(filtered_data)

# Plot gross_sales distribution
ggplot() +
  geom_density(aes(x = filtered_data$gross_sales), color = "black", fill = "black", alpha = 0.2) +
  labs(
    title = "Distribution of gross_sales",
    x = "Sales Value",
    y = "Density",
    color = NULL
  ) +
  theme_minimal()

summary(filtered_data$net_sales)

# Plot net_sales distribution
ggplot() +
  geom_density(aes(x = filtered_data$net_sales), color = "black", fill = "black", alpha = 0.2) +
  labs(
    title = "Distribution of net_sales",
    x = "Sales Value",
    y = "Density",
    color = NULL
  ) +
  theme_minimal()

# plot gross and net sales distributions together
ggplot() +
  geom_density(aes(x = filtered_data$gross_sales), color = "black", fill = "black", alpha = 0.5) +
  geom_density(aes(x = filtered_data$net_sales), color = "grey", fill = "grey", alpha = 0.5) +
  labs(
    title = "Distribution of Gross and Net Sales",
    x = "Sales Value",
    y = "Density"
  ) +
  theme_minimal()

# 2. Plot distribution of sales across store types (we can plot at the same time gross and net sales, or PL and non PL gross sales)

# Boxplot of gross_sales by store_type
ggplot(filtered_data, aes(x = store_type, y = gross_sales)) +
  geom_boxplot(fill = "grey", color = "black") +
  labs(
    title = "Boxplot of Gross Sales by Store Type",
    x = "Store Type",
    y = "Gross Sales"
  ) +
  theme_minimal()

# Boxplot of net_sales by store_type
ggplot(filtered_data, aes(x = store_type, y = net_sales)) +
  geom_boxplot(fill = "grey", color = "black") +
  labs(
    title = "Boxplot of Net Sales by Store Type",
    x = "Store Type",
    y = "Net Sales"
  ) +
  theme_minimal()

ecomm <- filtered_data %>%
  filter(store_type == "ecommerce")

iper <- filtered_data %>%
  filter(store_type == "iperstore")

super <- filtered_data %>%
  filter(store_type == "superstore")

# Check for differences across store_types
summary(ecomm$gross_sales)
summary(iper$gross_sales)
summary(super$gross_sales)

table(filtered_data$store_type)

# Ecommerce much less times but higher mean of gross sales
# Iper has higher mean than super

# Rename
dataB_cleaned <- filtered_data

# Minimal sales tickets
strange <- dataB_cleaned %>%
  filter(gross_sales == 0.01)

strange2 <- dataB_cleaned %>%
  filter(gross_sales == 0.02)

subset <- dataB_cleaned %>%
  filter(gross_sales <= 0.10)

# Cannot figure out how to interpret these data, however:
# 1) cannot define a proper threshold to define a reliable or unreliable data without the description of ticket and measure of unit of the gross sales
# 2) it is 2595 obs on 2071165 obs (0.1% of total observations) with a very small result in sales

# In conclusion these obs are being kept into account in the developement of RFM

#### RFM ANALYSIS ####

##### TICKET DATA #####

dataB_cleaned <- dataB_cleaned %>%
  mutate(date = as.Date(date))

# There are some cases in which more tickets are associated to the same customer in the same day

# Create ticket data set grouping by customer_id and date and summarizing fields
tickets <- dataB_cleaned %>%
  group_by(id_customer, date) %>%
  summarise(
    ticket_id = first(ticket_id),
    store_id = first(store_id),
    PL_gross_sales = sum(PL_gross_sales),
    net_sales = sum(net_sales),
    gross_sales = sum(gross_sales),
    number_items_other = sum(number_items_other),
    number_item_PL = sum(number_item_PL),
    # Adding store type counts
    superstore_visits = sum(store_type == "superstore"),
    iperstore_visits = sum(store_type == "iperstore"),
    ecommerce_visits = sum(store_type == "e-commerce")
  ) %>%
  ungroup()

##### OUTLIERS REMOVAL (DISCOUNT) #####

#Add interpurchase time
tickets2 <- tickets %>%
  arrange(id_customer, date) %>% 
  group_by(id_customer) %>% 
  mutate(interpurchase_time = as.numeric(difftime(date, lag(date), units = "days"))) %>%
  ungroup() 

tickets2$tot_discount=tickets2$gross_sales-tickets2$net_sales

library(lubridate)

tickets2 <- tickets2 %>%
  mutate(month = month(date))
head(tickets2)

tickets_monthly <- tickets2 %>%
  group_by(id_customer, month) %>%
  summarise(
    total_PL_gross_sales = sum(PL_gross_sales, na.rm = TRUE),
    total_net_sales = sum(net_sales, na.rm = TRUE),
    total_gross_sales = sum(gross_sales, na.rm = TRUE),
    total_number_items_other = sum(number_items_other, na.rm = TRUE),
    total_number_item_PL = sum(number_item_PL, na.rm = TRUE),
    avg_interpurchase_time = mean(interpurchase_time, na.rm = TRUE),
    ticket_count = n(),
    total_discount=sum(tot_discount)
  ) %>%
  ungroup()

View(tickets_monthly)

tickets_monthly$discount_perc=tickets_monthly$total_discount/tickets_monthly$total_gross_sales
tickets_monthly$total_items=tickets_monthly$total_number_items_other+tickets_monthly$total_number_item_PL
tickets_monthly$PL_perc= tickets_monthly$total_number_item_PL/tickets_monthly$total_items

percentiles <- tickets_monthly %>%
  summarise(
    p95_disc= quantile(discount_perc, 0.95),
    p96_disc= quantile(discount_perc, 0.96),
    p97_disc= quantile(discount_perc, 0.97),
    p98_disc= quantile(discount_perc, 0.98),
    p99_disc= quantile(discount_perc, 0.99),
  )
percentiles

summary(tickets_monthly)

# p95_disc  p96_disc  p97_disc  p98_disc  p99_disc
# 0.468     0.502     0.548     0.628    0.843

# Huge increase from 98th to 99th percentile
# We remove the 99th percentile, also because of common sense
disc_perc = tickets_monthly[which(tickets_monthly$discount_perc>0.843),]

length(table(disc_perc$id_customer)) #2357
length(table(tickets_monthly$id_customer)) #24921

# Take apart transactions of customers with suspicious discount percentage
# from data for churn
tickets_monthly<- tickets_monthly %>%
  anti_join(disc_perc, by = "id_customer")

# Take apart transactions of customers with suspicious discount percentage
# from data for rfm
tickets <- tickets %>%
  anti_join(disc_perc, by = "id_customer")

##### RFM PARAMETERS #####

# Check the latest date in the dataset
summary(dataB_cleaned$date) # 2021-12-31

# Define reference date for recency
reference_date <- as.Date('2021-12-31')

# Store monetary, recency, frequency and other measures by customers for RFM
rfm_analysis <- tickets %>%
  group_by(id_customer) %>%
  summarise(
    
    # Measures strictly for RFM
    
    recency = as.numeric(difftime(reference_date, max(date), units = 'days')),
    frequency = n_distinct(ticket_id),
    monetary = sum(gross_sales),
    first_purchase = min(date),
    last_purchase = max(date),
    avg_interpurchase_time = if (n()>1) mean(as.numeric(difftime(sort(date)[-1], sort(date)[-n()])))else NA_real_,
    std_dev_interpurchase_time = if (n()>1) sd(as.numeric(difftime(sort(date)[-1], sort(date)[-n()])))else NA_real_,
    avg_ticket = as.numeric(mean(gross_sales)),
    std_dev_ticket = as.numeric(sd(gross_sales)),
    
    # Additional indicators to analyze type of customers
    
    Total_Net = sum(net_sales),
    Total_PLGross = sum(PL_gross_sales),
    # PL_gross_sales percentage over total gross
    PL_share = sum(PL_gross_sales)/sum(gross_sales),
    # Average discount obtained
    Avg_Discount = (sum(gross_sales) - sum(net_sales))/sum(gross_sales),
    # Average Price PL (0 if the quantity is 0)
    Avg_PLPrice = if_else(sum(number_item_PL) == 0, 0, sum(PL_gross_sales) / sum(number_item_PL)),
    # Average Price Others (0 if the quantity is 0)
    Avg_OtherPrice = if_else(sum(number_items_other) == 0, 0, (sum(gross_sales) - sum(PL_gross_sales))/sum(number_items_other)),
    # Total number of items purchased
    Num_items = sum(number_item_PL) + sum(number_items_other),
    # Store types visits
    superstore_visits = sum(superstore_visits),
    iperstore_visits = sum(iperstore_visits),
    ecommerce_visits = sum(ecommerce_visits)
  ) %>%
  ungroup()

summary(rfm_analysis$monetary)
summary(rfm_analysis$Total_Net)

##### SINGLE BUYERS #####

# Isolate single purchasers
Single_purchasers <- rfm_analysis %>%
  filter(is.na(avg_interpurchase_time) | avg_interpurchase_time == 0)

# You will notice that:
# 1. concentrated on last part of December and month of July
# 2. Only physical store types
# An hypothesis could be that they're customers on holidays and this is the reason why they're single buyers

Single_purchasers$month <- format(Single_purchasers$first_purchase, "%m")  # Extracts month as a 2-digit number

# Convert 'month' to a numeric column for sorting and plotting
Single_purchasers$month <- as.numeric(Single_purchasers$month)

# Step 3: Create a histogram
ggplot(Single_purchasers, aes(x = month)) +
  geom_histogram(binwidth = 1, fill = "steelblue", color = "black") +
  scale_x_continuous(breaks = 1:12, labels = month.name) +  # Use month names as x-axis labels
  labs(title = "Frequency of Purchases by Month",
       x = "Month",
       y = "Frequency") +
  theme_minimal()

rfm_analysis <- rfm_analysis %>%
  filter(!(is.na(avg_interpurchase_time) | avg_interpurchase_time == 0))

##### ANOMALIES #####

# Calculate 95-99 percentile by frequency and monetary
percentiles <- rfm_analysis %>%
  summarise(
    p95_frequency= quantile(frequency, 0.95),
    p96_frequency= quantile(frequency, 0.96),
    p97_frequency= quantile(frequency, 0.97),
    p98_frequency= quantile(frequency, 0.98),
    p99_frequency= quantile(frequency, 0.99),
    p95_monetary= quantile(monetary, 0.95),
    p96_monetary= quantile(monetary, 0.96),
    p97_monetary= quantile(monetary, 0.97),
    p98_monetary= quantile(monetary, 0.98),
    p99_monetary= quantile(monetary, 0.99),
  )

# Check if difference between consecutive percentiles exceeds 50%
check_anomaly_treshold <- function(values){
  diff(values)/head(values, -1) > 0.5
}

# Identify anomalies
frequency_percentiles <- c(percentiles$p95_frequency, percentiles$p96_frequency,
                           percentiles$p97_frequency, percentiles$p98_frequency, percentiles$p99_frequency)
monetary_percentiles <- c(percentiles$p95_monetary, percentiles$p96_monetary,
                          percentiles$p97_monetary, percentiles$p98_monetary, percentiles$p99_monetary)

# Treshold for frequency and monetary
frequency_treshold <- ifelse(any(check_anomaly_treshold(frequency_percentiles)), tail(frequency_percentiles, 1), NA)
monetary_treshold <- ifelse(any(check_anomaly_treshold(monetary_percentiles)), tail(monetary_percentiles, 1), NA)

# Create the group rfm_anomalies based on the limits
rfm_anomaly <- rfm_analysis %>%
  filter(
    (frequency > frequency_treshold & !is.na(frequency_treshold)) |
      (monetary > monetary_treshold & !is.na(monetary_treshold))
  ) %>%
  mutate(
    anomaly = case_when(
      frequency > frequency_treshold ~ 'frequency',
      monetary > monetary_treshold ~ 'monetary'
    )
  )

# No anomalies, clear also from the thresholds resulting in NA values

#### RFM CLUSTERING ####

# Actually before defining the quantiles to have classes of customers' measures
# we should analyze the distribution of recency, frequency and monetary

# Histogram for recency
pl1 <- ggplot(rfm_analysis, aes(x = recency)) + 
  geom_histogram(fill = "steelblue", color = "black") + 
  labs(title = "Distribution of Recency", x = "Recency", y = "Count")

pl1

summary(rfm_analysis$recency)

percentiles <- rfm_analysis %>%
  summarise(
    p90_recency= quantile(recency, 0.90),
    p80_recency= quantile(recency, 0.80),
    p70_recency= quantile(recency, 0.70),
    p60_recency= quantile(recency, 0.60),
    p50_recency= quantile(recency, 0.50),
    p40_recency= quantile(recency, 0.40),
    p30_recency= quantile(recency, 0.30),
    p20_recency= quantile(recency, 0.20),
    p10_recency= quantile(recency, 0.10),
  )

percentiles

# The idea is that until 40% we have 0 or 1 recency
# It wouldn't make sense to distinguish between today or yesterday as last time at the shop
# The two customers could have the same behavior but just different "starting points"

# In this way we divide into today/yesterday, about half a week ago and then one or more week ago

# Histogram for frequency
pl2 <- ggplot(rfm_analysis, aes(x = frequency)) + 
  geom_histogram(fill = "steelblue", color = "black") + 
  labs(title = "Distribution of Frequency", x = "Frequency", y = "Count")

pl2

summary(rfm_analysis$frequency)

percentiles <- rfm_analysis %>%
  summarise(
    p90_frequency= quantile(frequency, 0.90),
    p80_frequency= quantile(frequency, 0.80),
    p70_frequency= quantile(frequency, 0.70),
    p60_frequency= quantile(frequency, 0.60),
    p50_frequency= quantile(frequency, 0.50),
    p40_frequency= quantile(frequency, 0.40),
    p30_frequency= quantile(frequency, 0.30),
    p20_frequency= quantile(frequency, 0.20),
    p10_frequency= quantile(frequency, 0.10),
  )

percentiles

# We can take 30-70, since 30 goes less than once a week
# from 30 to 70 is on average once a week/week and half
# above 70 we're twice a week or more

# Histogram for monetary
pl3 <- ggplot(rfm_analysis, aes(x = monetary)) + 
  geom_histogram(fill = "steelblue", color = "black") + 
  labs(title = "Distribution of Monetary", x = "Monetary", y = "Count")

pl3

summary(rfm_analysis$monetary)

percentiles <- rfm_analysis %>%
  summarise(
    p90_monetary= quantile(monetary, 0.90),
    p80_monetary= quantile(monetary, 0.80),
    p70_monetary= quantile(monetary, 0.70),
    p60_monetary= quantile(monetary, 0.60),
    p50_monetary= quantile(monetary, 0.50),
    p40_monetary= quantile(monetary, 0.40),
    p30_monetary= quantile(monetary, 0.30),
    p20_monetary= quantile(monetary, 0.20),
    p10_monetary= quantile(monetary, 0.10),
  )

percentiles

# Again 30-70 seems suitable, maybe even 30/80 to be more precise

library(patchwork)

# Combine the plots vertically
combined_plot <- pl1 / pl2 / pl3

# Display the combined plot
print(combined_plot)

# For frequency and monetary usual thresholds of 50/80 seems appropriate

# Define percentiles according to the rule you prefer
percentiles_rfm <- rfm_analysis %>%
  summarise(
    p40_recency = quantile(recency, 0.40),
    p60_recency = quantile(recency, 0.60),
    p30_frequency = quantile(frequency, 0.30),
    p70_frequency = quantile(frequency, 0.70),
    p30_monetary = quantile(monetary, 0.30),
    p80_monetary = quantile(monetary, 0.80),
  )

# Describe R, F and M in rfm_analysis
rfm_analysis <- rfm_analysis %>%
  mutate(
    # R (Recency): H if recency < 40th percentile, M if [40th-60th], L if above 60th
    R = case_when(
      recency <= percentiles_rfm$p40_recency ~ "H",
      recency <= percentiles_rfm$p60_recency ~ "M",
      TRUE ~ "L"
    ),
    # F (Frequency): H if frequency > 70th percentile, M if [30th-70th], L if below 30th
    F = case_when(
      frequency >= percentiles_rfm$p70_frequency ~ "H",
      frequency >= percentiles_rfm$p30_frequency ~ "M",
      TRUE ~ "L"
    ),
    # M (Monetary): H if monetary > 80th percentile, M if [30th-80th], L if below 30th
    M = case_when(
      monetary >= percentiles_rfm$p80_monetary ~ "H",
      monetary >= percentiles_rfm$p30_monetary ~ "M",
      TRUE ~ "L"
    )
  )

# Associate classes of customers
rfm_analysis <- rfm_analysis %>%
  mutate(
    cluster_descr = case_when(
      R == "H" & F == "H" & M == "H" ~ "Champions",
      R == "H" & F == "H" & M == "M" ~ "Champions",
      R == "H" & F == "M" & M == "H" ~ "Champions",
      
      R == "M" & F == "H" & M == "H" ~ "Loyal",
      R == "M" & F == "H" & M == "M" ~ "Loyal",
      R == "M" & F == "M" & M == "H" ~ "Loyal",
      
      R == "L" & F == "M" & M == "H" ~ "Cannot lose",
      R == "L" & F == "H" & M == "H" ~ "Cannot lose",
      R == "L" & F == "H" & M == "M" ~ "Cannot lose",
      R == "L" & F == "H" & M == "L" ~ "Cannot lose",
      
      R == "H" & F == "M" & M == "M" ~ "Potential Loyalist",
      R == "H" & F == "M" & M == "L" ~ "Potential Loyalist",
      R == "H" & F == "L" & M == "M" ~ "Potential Loyalist",
      R == "H" & F == "H" & M == "L" ~ "Potential Loyalist",
      
      R == "H" & F == "L" & M == "L" ~ "As New",
      R == "H" & F == "L" & M == "H" ~ "As New",
      R == "M" & F == "H" & M == "L" ~ "As New",
      
      R == "M" & F == "L" & M == "H" ~ "ToReactivate",
      R == "M" & F == "L" & M == "M" ~ "ToReactivate",
      
      R == "M" & F == "M" & M == "M" ~ "Searching for attention",
      R == "M" & F == "M" & M == "L" ~ "Searching for attention",
      
      R == "L" & F == "L" & M == "M" ~ "About to sleep",
      R == "L" & F == "M" & M == "M" ~ "About to sleep",
      R == "L" & F == "L" & M == "H" ~ "About to sleep",
      
      R == "M" & F == "L" & M == "L" ~ "Bad",
      R == "L" & F == "M" & M == "L" ~ "Bad",
      R == "L" & F == "L" & M == "L" ~ "Bad"
    )
  )

# Check for missing values
table(is.na(rfm_analysis$cluster_descr))

# To confirm the choice of gross sales as monetary metric
cor(rfm_analysis$monetary, rfm_analysis$Total_Net) # 0.9935

##### REGULARITY ANALYSIS #####

# Variance coefficient frequency
rfm_analysis <-  rfm_analysis %>%
  mutate(
    interpurchase_CV = ifelse(!is.na(std_dev_interpurchase_time) & avg_interpurchase_time > 0,
                              std_dev_interpurchase_time / avg_interpurchase_time, NA)
  )

rfm_analysis <- rfm_analysis %>%
  mutate(
    regularity_F = case_when(
      interpurchase_CV <= 0.5 ~ "Highly Regular",
      interpurchase_CV > 0.5 & interpurchase_CV <= 1.0 ~ 'Moderately Regular',
      interpurchase_CV > 1.0 & interpurchase_CV <= 1.5 ~ 'Moderately Irregular',
      interpurchase_CV > 1.5 ~ 'Highly Irregular',
      TRUE ~ 'Unknown'
    )
  )

# Variance coefficient monetary
rfm_analysis <-  rfm_analysis %>%
  mutate(
    monetary_CV = ifelse(!is.na(std_dev_ticket) & avg_ticket > 0,
                         std_dev_ticket / avg_ticket, NA)
  )

rfm_analysis <- rfm_analysis %>%
  mutate(
    regularity_M = case_when(
      monetary_CV <= 0.5 ~ 'Highly Regular',
      monetary_CV > 0.5 & monetary_CV <= 1.0 ~ 'Moderately Regular',
      monetary_CV > 1.0 & monetary_CV <= 1.5 ~ 'Moderately Irregular',
      monetary_CV > 1.5 ~ 'Highly Irregular',
      TRUE ~ 'Unknown'
    )
  )

# Refining R to consider subjectivity in the term
rfm_analysis <- rfm_analysis %>%
  mutate(
    R_subjective = case_when(
      recency <= avg_interpurchase_time ~ 'H',
      recency > avg_interpurchase_time & recency <= avg_interpurchase_time + std_dev_interpurchase_time ~ 'M',
      recency > avg_interpurchase_time + std_dev_interpurchase_time ~ 'L',
      TRUE ~ 'Unknown'
    )
  )

#### INTERPRETATION ####

##### Count of customers in the classes #####

ggplot(rfm_analysis, aes(x = cluster_descr)) +
  geom_bar(fill = "steelblue", color = "black") +
  labs(
    title = "Histogram of Customer Counts by Cluster Category",
    x = "Cluster Category",
    y = "Number of Customers"
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

##### Store_types visits by clusters #####

# Summarize the data to calculate the total visits for each store type by cluster
rfm_summary <- rfm_analysis %>%
  group_by(cluster_descr) %>%
  summarise(
    superstore_total = sum(superstore_visits, na.rm = TRUE),
    iperstore_total = sum(iperstore_visits, na.rm = TRUE),
    ecommerce_total = sum(ecommerce_visits, na.rm = TRUE)
  )

library(tidyr)
# Convert the summarized data into long format for easier plotting
rfm_summary_long <- rfm_summary %>%
  pivot_longer(
    cols = c(superstore_total, iperstore_total, ecommerce_total),
    names_to = "store_type",
    values_to = "visit_count"
  )

# Create the plot
ggplot(rfm_summary_long, aes(x = cluster_descr, y = visit_count, fill = store_type)) +
  geom_bar(stat = "identity", position = position_dodge(width = 0.8), color = "black") +
  labs(
    title = "Store Type Usage by Customer Cluster",
    x = "Customer Cluster",
    y = "Total Visits",
    fill = "Store Type"
  ) +
  scale_fill_manual(
    values = c("superstore_total" = "steelblue", 
               "iperstore_total" = "midnightblue", 
               "ecommerce_total" = "darkgreen")
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

##### Gross sales by classes #####

# Boxplot of gross sales in the classes
ggplot(rfm_analysis, aes(x = cluster_descr, y = monetary)) +
  geom_boxplot(fill = "skyblue", color = "black") +
  labs(
    title = "Gross Sales Distribution by Customer Cluster",
    x = "Customer Cluster",
    y = "Gross Sales"
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

# Obviously is related to the creation of the classes, so that we see higher values on
# "cannot loose", "champions", "loyal" followed by "to reactivate" and "about to sleep"

##### Net Sales by cluster #####

# Boxplot of net sales in the classes
ggplot(rfm_analysis, aes(x = cluster_descr, y = Total_Net)) +
  geom_boxplot(fill = "skyblue", color = "black") +
  labs(
    title = "Net Sales Distribution by Customer Cluster",
    x = "Customer Cluster",
    y = "Net Sales"
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

# Same result on a different scale as imagined

##### Gross and Net absolute by clusters #####

# Summarize the data to calculate the total monetary and Total_Net values by cluster
rfm_summary <- rfm_analysis %>%
  group_by(cluster_descr) %>%
  summarise(
    monetary_total = sum(monetary, na.rm = TRUE),
    total_net_total = sum(Total_Net, na.rm = TRUE)
  )

# Convert the summarized data into long format
rfm_summary_long <- rfm_summary %>%
  pivot_longer(
    cols = c(monetary_total, total_net_total),
    names_to = "metric",
    values_to = "value"
  )

# Create the plot
ggplot(rfm_summary_long, aes(x = cluster_descr, y = value, fill = metric)) +
  geom_bar(stat = "identity", position = position_dodge(width = 0.8), color = "black") +
  labs(
    title = "Monetary and Total Net Usage by Customer Cluster",
    x = "Customer Cluster",
    y = "Total Value",
    fill = "Metric"
  ) +
  scale_fill_manual(
    values = c("monetary_total" = "midnightblue", "total_net_total" = "steelblue"),
    labels = c("Monetary", "Total Net")
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

# Seems proportionally the same situation for all the clusters

##### PL percentage by cluster #####

# Summarise the PL_gross_sales percentage
data <- rfm_analysis %>%
  group_by(cluster_descr) %>%
  summarise(
    PL_share = ((sum(Total_PLGross))/(sum(monetary))) * 100
  )

# Arrange data by PL_share in descending order
data <- data %>%
  arrange(desc(PL_share))

View(data)

# Pl share across customer classes
ggplot(data, aes(x = reorder(cluster_descr, PL_share), y = PL_share)) +
  geom_bar(stat = "identity", fill = "steelblue", color = "black") +
  coord_flip() +
  labs(
    title = "PL Share by Cluster",
    x = "Customer Cluster",
    y = "PL Share (%)"
  ) +
  theme_minimal()

# Values all close to each other
# Anyway, Champions, Loyal, Potential Loyalist and Searching for attention have a slight difference
# with the lower classes

rfm_analysis <- rfm_analysis %>%
  mutate(PL_share = PL_share * 100)

# Create the boxplot
ggplot(rfm_analysis, aes(x = cluster_descr, y = PL_share)) +
  geom_boxplot(fill = "skyblue", color = "black") +
  labs(
    title = "PL Share Distribution by Customer Cluster",
    x = "Customer Cluster",
    y = "PL Share (%)"
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

# Not significant insight.

##### Average Prices #####

# Average Price PL vs Average Price others in the classes
data <- rfm_analysis %>%
  group_by(cluster_descr) %>%
  summarise(
    avg_price_PL = mean(Avg_PLPrice),
    avg_price_other = mean(Avg_OtherPrice),
    avg_price = sum(monetary)/sum(Num_items)
  )

ggplot(data, aes(x = cluster_descr)) +
  geom_line(aes(y = avg_price_PL, color = "Avg Price PL"), size = 1) +
  geom_point(aes(y = avg_price_PL, color = "Avg Price PL"), size = 2) +
  geom_line(aes(y = avg_price_other, color = "Avg Price Other"), size = 1) +
  geom_point(aes(y = avg_price_other, color = "Avg Price Other"), size = 2) +
  geom_line(aes(y = avg_price, color = "Avg Price"), size = 1) +
  geom_point(aes(y = avg_price, color = "Avg Price"), size = 2) +
  scale_color_manual(
    values = c("Avg Price PL" = "steelblue", "Avg Price Other" = "midnightblue", "Avg Price" = "darkred")
  ) +
  labs(
    title = "Average Prices by Customer Cluster",
    x = "Customer Cluster",
    y = "Average Price",
    color = "Price Type"
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  ) 

##### Discount by clusters #####

# Average discount in the classes
ggplot(rfm_analysis, aes(x = cluster_descr, y = Avg_Discount)) +
  geom_boxplot(fill = "lightblue", color = "black") +
  labs(
    title = "Average Discount by Customer Cluster",
    x = "Customer Cluster",
    y = "Average Discount"
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

# The mean is balanced, we just see that Bad customers have larger amount of outliers
# Maybe they showed up only in presence of particular offers in the past,
# and could not been retained

##### Regularity monetary #####

ggplot(rfm_analysis, aes(x = cluster_descr, y = monetary_CV)) +
  geom_boxplot(fill = "lightblue", color = "black") +
  labs(
    title = "Average Monetary CV by Customer Cluster",
    x = "Customer Cluster",
    y = "Average Monetary CV"
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

##### Regularity frequency #####

ggplot(rfm_analysis, aes(x = cluster_descr, y = interpurchase_CV)) +
  geom_boxplot(fill = "lightblue", color = "black") +
  labs(
    title = "Average Interpurchase CV by Customer Cluster",
    x = "Customer Cluster",
    y = "Average Interpurchase CV"
  ) +
  theme_minimal() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

##### 2 dimensions, interpurchase CV vs monetary CV coloured by cluster #####

# Create scatter plot
ggplot(rfm_analysis, aes(x = interpurchase_CV, y = monetary_CV, color = cluster_descr)) +
  geom_point(size = 1) +  
  scale_color_viridis_d() + 
  labs(title = "Scatter plot: Interpurchase vs Monetary CV by Cluster",
       x = "Interpurchase CV", 
       y = "Monetary CV",
       color = "Cluster") +
  theme_minimal() +  
  theme(text = element_text(size = 14))

# Actually shows that:
# (i) Champions and Loyal are on a steeper direction (low interpurchase cv, higher moentary cv)
# (ii) Bad are on a more relaxed direction, having more interpurchase cv than monetary.

# let's see for each cluster separately

# Create scatter plot with faceting in a 3x3 grid
ggplot(rfm_analysis, aes(x = interpurchase_CV, y = monetary_CV, color = cluster_descr)) +  
  geom_point(size = 1) +
  labs(title = "Scatter plot: Interpurchase vs Monetary CV by Cluster", 
       x = "Interpurchase CV", 
       y = "Monetary CV") + 
  theme_minimal() +  
  theme(text = element_text(size = 14)) +  
  facet_wrap(~cluster_descr, scales = "fixed", ncol = 3)

##### ADDITIONAL SUMMARIES FOR SLIDE USE #####

cluster_summary <- rfm_analysis %>%
  group_by(cluster_descr) %>%
  summarize(
    customers_in_cluster = n_distinct(id_customer),        
    revenue_monetary = sum(monetary, na.rm = TRUE),        
    revenue_net_sales = sum(Total_Net, na.rm = TRUE),
    revenue_PL_gross_sales = sum(Total_PLGross, na.rm = TRUE)
  ) %>%
  mutate(
    total_customers = sum(customers_in_cluster),           
    total_monetary = sum(revenue_monetary),                
    total_net_sales = sum(revenue_net_sales),
    total_PL_gross_sales = sum(revenue_PL_gross_sales), 
    percentage_customers = (customers_in_cluster / total_customers) * 100, 
    percentage_monetary = (revenue_monetary / total_monetary) * 100,       
    percentage_net_sales = (revenue_net_sales / total_net_sales) * 100,
    percentage_PL = (revenue_PL_gross_sales / revenue_monetary) * 100 
  ) %>%
  select(cluster_descr, customers_in_cluster, percentage_customers, percentage_monetary, percentage_net_sales, percentage_PL)

# Print the summarized data
print(cluster_summary)

# Summarize data by month
monthly_summary <- Single_purchasers %>%
  group_by(month) %>%
  summarize(
    customers_in_month = n_distinct(id_customer),
    total_revenue = sum(monetary, na.rm = TRUE)
  ) %>%
  mutate(
    total_customers = sum(customers_in_month),    # Total unique customers
    percentage_customers = (customers_in_month / total_customers) * 100,
    average_ticket = total_revenue / customers_in_month
  ) %>%
  select(month, percentage_customers, average_ticket)

# Print the summarized data
print(monthly_summary)

#### SAVE USEFUL DATA ####

write.csv(dataB_cleaned, "datasetB_cleaned.csv", row.names = FALSE)
write.csv(tickets, "tickets_data.csv", row.names = FALSE)
write.csv(rfm_analysis, "rfm_data.csv", row.names = FALSE)

#### CHURN ####

#Rename monetary and frequency
tickets_monthly = tickets_monthly %>%
  rename(
    monetary = total_net_sales,
    frequency = ticket_count
  )

# Find the month of the first purchase of each customer
first_month_per_customer = tickets_monthly %>%
  group_by(id_customer) %>%
  summarise(first_month = min(month)) %>%
  ungroup()

table(first_month_per_customer$first_month)
#1     2     3     4     5     6     7     8     9    10    11    12 
#19727   957   389   276   226   228   221    83    81    96    87   193  
#Most of the customers start buying in January; going on with time the number of new activations decreases


#METTERE ANCHE GRAFICI DISTRIBUZIONE MOENTARY E FREQUENCY NEI MEIS QUI O DA QUALCHE ALTRA PARTE

#For HMM some constarints in term of minimum observations are set

#First purchasing-month identification
tickets_monthly = tickets_monthly %>%
  left_join(first_month_per_customer, by = "id_customer")


#Keep customers with a minimum of 9 months of life in the retailer's dataset (first purchase no later than on April)
tickets_monthly = tickets_monthly %>%
  filter(first_month <= 4)
length(unique(tickets_monthly$id_customer))#21349
#Check with the values found with table(first_month_per_customer$first_month)
19727  + 957  + 389 +  276 #21349 ok

#Keep only customers that have a minimum of 6 months with transactions
tickets_monthly = tickets_monthly %>%
  group_by(id_customer) %>%
  filter(n() >= 6) %>%
  ungroup()
length(unique(tickets_monthly$id_customer)) #20737 customers remaining


#Add missing months for each customer 
#If a customer didn't buy in a certain month, for the moents his id_customer does not appear in the dataset
#To run the HMM, lines with monetary and frequency set to 0 are introduced in the months in which rthe customer did not buy (no purchases/not a customer yet)
all_months = expand.grid(
  id_customer = unique(tickets_monthly$id_customer),
  month = 1:12 
)
View(all_months)

full_tickets = all_months %>%
  left_join(tickets_monthly, by = c("id_customer", "month"))


full_tickets = full_tickets %>%
  mutate(
    monetary = ifelse(is.na(monetary), 0, monetary),
    frequency = ifelse(is.na(frequency), 0, frequency),
    PL_perc = ifelse(is.na(PL_perc), 0, PL_perc), 
    total_items = ifelse(is.na(total_items), 0, total_items),
  )
View(full_tickets)

full_tickets$total_PL_gross_sales=NULL
full_tickets$total_gross_sales=NULL
full_tickets$total_number_items_other=NULL
full_tickets$first_month=NULL

full_tickets <- full_tickets %>%
  arrange(id_customer, month)

View(full_tickets)


#HIDDEN MARKOV MODELS

#Monetary and frequency distribution analysis
ggplot(full_tickets, aes(x = monetary)) +
  geom_histogram(color = "black", bins = 30) +
  facet_wrap(~ month, ncol = 3) +
  labs(
    title = "Monetary Histogram by month",
    x = "Monetary",
    y = "Number of observations"
  ) +
  theme_minimal()

#Month-by-month distributions resemble either a log-normal or gamma distribution
#(Gamma distribution not modellable with library depmixS4)

#Log_monetary plot --> Check if the distribution gets closer to a normal
ggplot(full_tickets, aes(x = log(monetary +1 ))) +
  geom_histogram(color = "black", bins = 30) +
  facet_wrap(~ month, ncol = 3) +
  labs(
    title = "Log_Monetary Histogram by month",
    x = "Log_Monetary",
    y = "Number of observations"
  ) +
  theme_minimal()
#While not perfectly Gaussian, the distributions are better approximated through transformations.
#For the HMM, both monetary (modeled as a Gaussian with link = "log") and log_monetary (as a standard Gaussian) will be tested as observable output variables.

ggplot(full_tickets, aes(x = frequency)) +
  geom_histogram(color = "black", bins = 30) +
  facet_wrap(~ month, ncol = 3) +
  labs(
    title = "Frequency Histogram by month",
    x = "Frequency",
    y = "Number of observations"
  ) +
  theme_minimal()
#Frequency (discrete variable) modeled as a Poisson

full_tickets$log_monetary=log(full_tickets$monetary + 1)

#Monetary - Frequency correlation
correlation = cor(full_tickets$monetary, full_tickets$frequency, method = "pearson")
correlation #0.5301422 <0.7


#Trial 1: Monetary and frequency as observable variables (Gaussian and Poisson), 3 states
set.seed(5)
model_big = depmix(
  response = list(monetary ~ 1, frequency ~ 1),
  data = full_tickets,
  nstates = 3,
  family = list(gaussian(link = "log"), poisson()),
  ntimes = as.numeric(table(full_tickets$id_customer)), # Sequence lengths for each customer
  
)

fitted_model = fit(model_big) #logLik: -2216651 
summary(fitted_model)

#AIC
aic_value = AIC(fitted_model)
aic_value #4433337

#BIC
bic_value = BIC(fitted_model)
bic_value #4433514

#Frequency Values Conversion
log_lambdas = c(1.869, 0.793, 2.739)
frequency_means <- exp(log_lambdas)

data.frame(
  State = c("St1", "St2", "St3"),
  Frequency_Mean = frequency_means
)

#  State Frequency_Mean
#1   St1       6.481811
#2   St2       2.210017
#3   St3      15.471506

#Initial state probabilities model 
#pr1   pr2   pr3 
#0.558 0.216 0.227 

#Transition matrix 
#toS1  toS2  toS3
#fromS1 0.899 0.075 0.027
#fromS2 0.137 0.857 0.006
#fromS3 0.049 0.007 0.944

#Re1.(Intercept)  Re1.sd Re2.(Intercept)
#St1         250.152 147.717           1.869
#St2          53.184  47.316           0.793
#St3         418.726 260.166           2.739


#Trial 2: Log_monetary and Frequency as observable output (Gaussian and Poisson), 3 states
set.seed(5)
model_2 = depmix(
  response = list(log_monetary ~ 1, frequency ~ 1),,
  data = full_tickets,
  nstates = 3,
  family = list(gaussian(), poisson()),
  ntimes = as.numeric(table(full_tickets$id_customer)), 
  
)

fitted_model = fit(model_2) #logLik: -965435
summary(fitted_model)

#AIC
aic_value = AIC(fitted_model)
aic_value # 1930904

#BIC
bic_value = BIC(fitted_model)
bic_value #1931081

log_means = c(5.178, 2.757, 5.791)  
log_sd = c(0.743, 1.788, 0.575)     

#Monetary values conversion
original_means = exp(log_means) - 1  
original_sd = exp(log_means + log_sd) - exp(log_means)  

data.frame(
  State = c("St1", "St2", "St3"),
  Monetary_Mean = original_means,
  Monetary_SD = original_sd
)

#State Monetary_Mean Monetary_SD
#1   St1     176.32780   195.45651
#2   St2      14.75251    78.40791
#3   St3     326.34020   254.38606

#Estimated paarmeters for frequency
log_lambdas = c(1.757, 0.434, 2.707)  

#Frequency Values Conversion
frequency_means = exp(log_lambdas)

data.frame(
  State = c("St1", "St2", "St3"),
  Frequency_Mean = frequency_means
)

# State Frequency_Mean
#1   St1       5.795026
#2   St2       1.543419
#3   St3      14.984255


#Initial state probabilities model 
#pr1   pr2   pr3 
#0.558 0.216 0.227 

#Transition matrix 
#toS1  toS2  toS3
#fromS1 0.919 0.054 0.026
#fromS2 0.158 0.835 0.008
#fromS3 0.047 0.006 0.947

#Model 1 and two are similar in terms of interpretation ibitial probabilties and transition matrixes
#Both the models classify customers based on moentary and frequency, into an average class(S1), a low value class (S2) and a high value class (S3)
#Monetary means are quite different between the two models, and also frequency values slightly differ.
#Log likelihood is higher for the second model, while both AIC and BIC are lower, so that model_one is the preferred for the moment

#Trial 3: Log_monetary and Frequency as observable output (Gaussian and Poisson), 2 states
set.seed(5)
model_2 = depmix(
  response = list(log_monetary ~ 1, frequency ~ 1),,
  data = full_tickets,
  nstates = 2,
  family = list(gaussian(), poisson()),
  ntimes = as.numeric(table(full_tickets$id_customer)), 
  
)

fitted_model = fit(model_2) #-1076013 
summary(fitted_model)

#AIC
aic_value = AIC(fitted_model)# 2152044
aic_value 

#BIC
bic_value = BIC(fitted_model) #2152138
bic_value 

#Transition matrix 
#toS1  toS2
#fromS1 0.948 0.052
#fromS2 0.054 0.946

#This model has higher values of AIC and BIC with respect to the equivalent model with three states.
#Additionally, the transition matrix capture less variability : 
#There is no more track of the highly stable class 3 previously obtained
#And movements from the medium class are no more captured in the same way




#Model_2 is chosen and classes reordered, so to have:
#S1 BAD PERFORMERS mean(monetary) =  14.75, mean(frequency) = 1.54
#S2 AVERAGE PERFORMERS mean(monetary)=176.33, mean(frequency)=5.80
#S3 TOP PERFORMERS mean(monetary)=326.34 mean(frequency)=14.98


params = getpars(fitted_model)
new_order = c(3, 1, 2) 
params_reordered = params
params_reordered[1:3] = params[new_order]
fitted_model_reordered = setpars(fitted_model, params_reordered)
fitted_model_reordered = fit(fitted_model_reordered)
summary(fitted_model_reordered)

#Get posterior probabilities for each customer in each month and add them to the original  (for each month; probability of belonging to each class and most probable state)
posteriors=posterior(fitted_model_reordered)
#View(posteriors)

full_tickets = cbind(full_tickets, posteriors)
View(full_tickets)

#Ad previous state column
full_tickets = full_tickets %>%
  group_by(id_customer) %>%
  mutate(previous_state = lag(state, default = first(state)))
View(full_tickets)


#In the dataset there are also lines in which monetary and frequency are 0 because the customer was not a buyer yet
#Identification of the first purchasing period
first_relevant_row = full_tickets %>%
  filter(monetary > 0) %>%
  group_by(id_customer) %>%
  summarise(first_relevant_month = min(month), .groups = "drop")

full_tickets = full_tickets %>%
  left_join(first_relevant_row, by = "id_customer") %>%
  mutate(relevant = month >= first_relevant_month) #Add a flag for relevant periods (after the first purchase)
#View(full_tickets)


#RULES DEFINITION 

customer_status = full_tickets %>%
  group_by(id_customer) %>%
  summarise(
    # Percentuale di osservazioni in Stato 2
    percent_state_1 = sum(state == 1 & relevant) / sum(relevant), 
    percent_state_2_3= (sum(state == 2 & relevant) + sum(state == 3 & relevant))/ sum(relevant),
    # Lunghezza massima di mesi consecutivi in Stati 2 o 3
    max_consecutive_2_or_3 = ifelse(
      any(state %in% c(2, 3)),
      max(rle(state %in% c(2, 3))$lengths[rle(state %in% c(2, 3))$values]),
      0  # Se non ci sono stati 2 o 3, restituisci 0
    ),
    
    # Lunghezza massima di mesi consecutivi in Stato 1
    max_consecutive_1 = ifelse(
      any(state == 1 & relevant),
      max(rle(state[relevant] == 1)$lengths[rle(state[relevant] == 1)$values]),
      0
    ),
    
    # Primo stato del cliente
    starting_state = first(state[relevant]),
    
    total_periods_in_1 = sum(state == 1 & relevant),
    total_states_in_2_or_3 = sum(state %in% c(2, 3) & relevant),
    
    # Verifica se entrambi i mesi 11 e 12 sono in State 2
    both_last_months_in_1 = all(state[month %in% c(11, 12)] == 1),
    both_last_months_in_2_or_3 = all(state[month %in% c(11, 12)] %in% c(2, 3)),
    
    last_two_months_monetary = sum(monetary[month %in% c(11, 12)], na.rm = TRUE),
    
    state_list = list(state[relevant]) #Save relevant states in a list
  )

#View(customer_status)


customer_status = customer_status %>%
  mutate(
    
    category = case_when(
      #Rule 1 : Customer starts in three and finishes the year in 1 --> Churner
      starting_state == 3 & both_last_months_in_1 ~ "Churner",
      
      #Rule 2: Customer starts in 2/3(good classes), finishes in 2/3 but in the middle he spends at least two months in 1 --> Irregular
      starting_state %in% c(2, 3) & both_last_months_in_2_or_3 & total_periods_in_1 >= 3 ~ "Irregular Customer",
      
      # Rule 3: Customer starts in 2/3(good classes), finishes in 2/3 and does not spend more than two periods in 1 --> Regular High
      starting_state %in% c(2, 3) & both_last_months_in_2_or_3 & total_periods_in_1 < 3 ~ "Regular High",
      
      # Rule 4: Customer starts in 2 and finishes in 1 --> Churner
      starting_state == 2 & both_last_months_in_1 ~ "Churner",
      
      # Rule 5: Customer starts in 1 and finishes in 1, never spends more than 3 consecutive periods in 2 or 3 and at the end of the period his moentary value is not zero --> Regular Low Value Customer
      starting_state == 1 & max_consecutive_2_or_3 <3 & both_last_months_in_1 & last_two_months_monetary > 0 ~ "Regular Low",
      
      # Rule 6 : Customer starts in 1 and at the end of the year there are no more transaction with his id_customer --> Churner
      starting_state == 1 & both_last_months_in_1 & last_two_months_monetary == 0 ~ "Churner",
      
      # Rule 7: Customer starts in 1 (possible period of assessment), stabilizes in 2/3 but at the end of the year he is again in class 1 --> Churner
      starting_state == 1 & max_consecutive_2_or_3 >= 3 & both_last_months_in_1 ~ "Churner",
      
      # Rules 9 and 10: Customer starts in 1, last two months are in a high class --> look at the overall amount of time spent in low class to discriminate between Regular High Customer or Irregular Customer
      starting_state == 1 & both_last_months_in_2_or_3 & percent_state_1<0.5 ~ "Regular High",
      starting_state == 1 & both_last_months_in_2_or_3 & percent_state_1>=0.5 ~ "Irregular Customer",
      
      # Rules 11 and 12: Customer starts in 1, last two months are one in a high class and one in a low class --> look at the overall amount of time spent in low class to discriminate between Regular Low Customer or Irregular Customer
      starting_state == 1 & !both_last_months_in_1 & !both_last_months_in_2_or_3 & percent_state_1 >= 0.7 ~ "Regular Low",
      starting_state == 1 & !both_last_months_in_1 & !both_last_months_in_2_or_3 & percent_state_1 <0.7 ~ "Irregular Customer",
      
      #Rules 13 and 14: Customer starts in 1, last two months are one in a high class and one in a low class --> look at the overall amount of time spent in high classes to discriminate between Regular High Customer or Irregular Customer
      starting_state%in% c(2, 3) & !both_last_months_in_1 & !both_last_months_in_2_or_3 & percent_state_2_3 >= 0.7 ~ "Regular High",
      starting_state%in% c(2, 3) & !both_last_months_in_1 & !both_last_months_in_2_or_3 & percent_state_2_3<0.7 ~ "Irregular Customer",
      
      #Check for not classified customer
      TRUE ~ "Other"
    )
  )

table(customer_status$category)
#Churner Irregular Customer       Regular High        Regular Low 
#1392               2021              15235               2089 

#NB: Rules try to take into account possible problems related to monthly aggregation
#If a customer spent a couple of months in a low class in the middle of it's relationship with the retailer, it's not enough to classify him as a churner
#December is an exceptional month, in which some customers tha are used to spend a lot during the all yer decrease their expenditure (checked using just December as churning condition period)
#and others with a low transaction history seem to become more important --> we look at the last two months to allocate to classes

#Add category to every client of full_tickets
full_tickets = full_tickets %>%
  left_join(customer_status, by = "id_customer")

#Customers subsets
regular_low=full_tickets[which(full_tickets$category=="Regular Low"),]
regular_high=full_tickets[which(full_tickets$category=="Regular High"),]
irregular=full_tickets[which(full_tickets$category=="Irregular Customer"),]
churners=full_tickets[which(full_tickets$category=="Churner"),]

#Explorartory Analysis of classes

# Regular low aggregation
regular_low_trend = regular_low %>%
  group_by(month) %>%
  summarise(
    avg_prob_state_1 = mean(S1, na.rm = TRUE),
    avg_prob_state_2 = mean(S2, na.rm = TRUE),
    avg_prob_state_3 = mean(S3, na.rm = TRUE),
    avg_PL_perc = mean(PL_perc, na.rm = TRUE),
    avg_discount_perc = mean(discount_perc, na.rm = TRUE),
    total_items=sum(total_items,na.rm = TRUE),
    total_items_PL=sum(total_number_item_PL,na.rm = TRUE)
  )
regular_low_trend$avg_PL_perc=regular_low_trend$total_items_PL/regular_low_trend$total_items

# Regular High Aggregation
regular_high_trend = regular_high %>%
  group_by(month) %>%
  summarise(
    avg_prob_state_1 = mean(S1, na.rm = TRUE),
    avg_prob_state_2 = mean(S2, na.rm = TRUE),
    avg_prob_state_3 = mean(S3, na.rm = TRUE),
    avg_PL_perc = mean(PL_perc, na.rm = TRUE),
    avg_discount_perc = mean(discount_perc, na.rm = TRUE),
    total_items=sum(total_items,na.rm = TRUE),
    total_items_PL=sum(total_number_item_PL,na.rm = TRUE)
  )
regular_high_trend$avg_PL_perc=regular_high_trend$total_items_PL/regular_high_trend$total_items

# Irregular Customers aggregation
irregular_trend = irregular %>%
  group_by(month) %>%
  summarise(
    avg_prob_state_1 = mean(S1, na.rm = TRUE),
    avg_prob_state_2 = mean(S2, na.rm = TRUE),
    avg_prob_state_3 = mean(S3, na.rm = TRUE),
    avg_PL_perc = mean(PL_perc, na.rm = TRUE),
    avg_discount_perc = mean(discount_perc, na.rm = TRUE),
    total_items=sum(total_items,na.rm = TRUE),
    total_items_PL=sum(total_number_item_PL,na.rm = TRUE)
  )
irregular_trend$avg_PL_perc=irregular_trend$total_items_PL/irregular_trend$total_items

# Churners Aggregation
churners_trend = churners %>%
  group_by(month) %>%
  summarise(
    avg_prob_state_1 = mean(S1, na.rm = TRUE),
    avg_prob_state_2 = mean(S2, na.rm = TRUE),
    avg_prob_state_3 = mean(S3, na.rm = TRUE),
    avg_PL_perc = mean(PL_perc, na.rm = TRUE),
    avg_discount_perc = mean(discount_perc, na.rm = TRUE),
    total_items=sum(total_items,na.rm = TRUE),
    total_items_PL=sum(total_number_item_PL,na.rm = TRUE)
  )
churners_trend$avg_PL_perc=churners_trend$total_items_PL/churners_trend$total_items

View(churners_trend)

# Regular Low trend graph
ggplot(regular_low_trend, aes(x = month)) +
  #State probability lines over time
  geom_line(aes(y = avg_prob_state_1, color = "State 1"), size = 1) +
  geom_line(aes(y = avg_prob_state_2, color = "State 2"), size = 1) +
  geom_line(aes(y = avg_prob_state_3, color = "State 3"), size = 1) +
  
  #PL_perc and discount_perc lines
  geom_line(aes(y = avg_PL_perc , color = "PL_perc"), linetype = "dashed", size = 1) +
  geom_line(aes(y = avg_discount_perc , color = "Discount Perc"), linetype = "dashed", size = 1) +
  
  labs(
    title = "Probability trend - Regular Low Customers",
    x = "Month",
    y = "Probabilities and avg percentages",
    color = "Legend"
  ) +
  scale_color_manual(values = c(
    "State 1" = "red", "State 2" = "blue", "State 3" = "green",
    "PL_perc" = "purple", "Discount Perc" = "orange"
  )) +
  theme_minimal()

#Regular High trend graph
ggplot(regular_high_trend, aes(x = month)) +
  # State probability lines over time
  geom_line(aes(y = avg_prob_state_1, color = "State 1"), size = 1) +
  geom_line(aes(y = avg_prob_state_2, color = "State 2"), size = 1) +
  geom_line(aes(y = avg_prob_state_3, color = "State 3"), size = 1) +
  
  #PL_perc and discount_perc lines
  geom_line(aes(y = avg_PL_perc , color = "PL_perc"), linetype = "dashed", size = 1) +
  geom_line(aes(y = avg_discount_perc, color = "Discount Perc"), linetype = "dashed", size = 1) +
  
  labs(
    title = "Probability trend - Regular High Customers",
    x = "Month",
    y = "Probablities and avg percentages",
    color = "Legend"
  ) +
  scale_color_manual(values = c(
    "State 1" = "red", "State 2" = "blue", "State 3" = "green",
    "PL_perc" = "purple", "Discount Perc" = "orange"
  )) +
  theme_minimal()

#Irregular trend graph
ggplot(irregular_trend, aes(x = month)) +
  # State probability lines over time
  geom_line(aes(y = avg_prob_state_1, color = "State 1"), size = 1) +
  geom_line(aes(y = avg_prob_state_2, color = "State 2"), size = 1) +
  geom_line(aes(y = avg_prob_state_3, color = "State 3"), size = 1) +
  
  #PL_perc and discount_perc lines
  geom_line(aes(y = avg_PL_perc ,color = "PL_perc"), linetype = "dashed", size = 1) +
  geom_line(aes(y = avg_discount_perc , color = "Discount Perc"), linetype = "dashed", size = 1) +
  
  labs(
    title = "Probability trend - Irregular",
    x = "Month",
    y = "Probabilities and average percentages",
    color = "Legend"
  ) +
  scale_color_manual(values = c(
    "State 1" = "red", "State 2" = "blue", "State 3" = "green",
    "PL_perc" = "purple", "Discount Perc" = "orange"
  )) +
  theme_minimal()

#Churners trend graph
ggplot(churners_trend, aes(x = month)) +
  #State probability lines over time
  geom_line(aes(y = avg_prob_state_1, color = "State 1"), size = 1) +
  geom_line(aes(y = avg_prob_state_2, color = "State 2"), size = 1) +
  geom_line(aes(y = avg_prob_state_3, color = "State 3"), size = 1) +
  
  #Pl_perc and discount_perc lines
  geom_line(aes(y = avg_PL_perc , color = "PL_perc"), linetype = "dashed", size = 1) +
  geom_line(aes(y = avg_discount_perc, color = "Discount Perc"), linetype = "dashed", size = 1) +
  
  labs(
    title = "Probability trend - Churners",
    x = "Month",
    y = "Probabilities and avg percentages",
    color = "Legend"
  ) +
  scale_color_manual(values = c(
    "State 1" = "red", "State 2" = "blue", "State 3" = "green",
    "PL_perc" = "purple", "Discount Perc" = "orange"
  )) +
  theme_minimal()

#PL_perc by classes over the year
sum(regular_low_trend$total_items_PL)/sum(regular_low_trend$total_items) # 0.2780415
sum(regular_high_trend$total_items_PL)/sum(regular_high_trend$total_items) #0.3200316
sum(irregular_trend$total_items_PL)/sum(irregular_trend$total_items)  #0.2770001
sum(churners_trend$total_items_PL)/sum(churners_trend$total_items) #0.3162208

#TO PUT CONSIDERATIONS
#REGULAR LOW TREND --> For this class of customers the probability of belonging to class 1 remains stable over time, 
#they seem to show "more loyal behaviours" (prob State 2 increases) at the beginning of the year and even more in the end where perc_discount increases.
#They have the lowest PL_perc
#REGULAR HIGH TREND --> customers with low probability of belonging to class S1; 
#this probability is higher at the beginning (possible assessment period if customers are new) and in summer, that for them could not represent a signal of churn or just an absenteeism period.
#Highest value of PL_perc among all classes
#IRREGULAR TREND --> Most of the customers start with high probability of belonging to class 1 or 2, confirming the stability of class 3 suggested by the HMM's transition matrix
#There is a strong increase i the probability of belonging to class 2, suggesting a possible group of customers to make loyal
#Churners --> Strong increase in the probability of belonging to low class after July and October --> periods to monitor / understand reasons why
#(e.g people that leave and come back choosing an other shop? Erasmus students that turn back home? ... )
#Overall, these graphs start to suggest that PL_perc could have an impact in preventing or predicting churn and signal summer as an "extraordinary" period and gives macro-insights on calsses.

#PL_perc impact on churn analysis
#Take the best HMM model obtained and add transition  = ~ PL_perc to analyze if the percentage of private label items can influence customers' behaviour
set.seed(5)
model_pl = depmix(
  response = list(log_monetary ~ 1, frequency ~ 1),
  data = full_tickets,
  nstates = 3,
  family = list(gaussian(), poisson()),
  transition  = ~ PL_perc,
  ntimes = as.numeric(table(full_tickets$id_customer)), 
  
)

fitted_model_pl = fit(model_pl)
summary(fitted_model_pl) #-965346.1 

#AIC
aic_value = AIC(fitted_model_pl)
aic_value #1930738

#BIC
bic_value = BIC(fitted_model_pl)
bic_value #1930978

#Re-ordering classes
params = getpars(fitted_model_pl)
new_order = c(2,1,3) 
params_reordered = params
params_reordered[1:3] = params[new_order]
fitted_model_reordered_pl = setpars(fitted_model_pl, params_reordered)
fitted_model_reordered_pl= fit(fitted_model_reordered_pl)
summary(fitted_model_reordered_pl)


#Simulation analysis: what happens if PL_perc varies from 0 to 1? 

#Manually report coefficients from fitted_model_reordered_pl
coefficients = list(
  S1 = list(
    S1_to_S1 = c(intercept = 0, pl_perc = 0),  # Baseline (with PL_perc=0)
    S1_to_S2 = c(intercept = -1.7236271, pl_perc = 0.3240872),
    S1_to_S3 = c(intercept = -4.498597, pl_perc = -1.235806)
  ),
  S2 = list(
    S2_to_S1 = c(intercept = 0, pl_perc = 0),
    S2_to_S2 = c(intercept = 2.411560, pl_perc = 1.334157),
    S2_to_S3 = c(intercept = -1.171801, pl_perc = 1.456092)
  ),
  S3 = list(
    S3_to_S1 = c(intercept = 0, pl_perc = 0),
    S3_to_S2 = c(intercept = 2.414768, pl_perc = -1.019952),
    S3_to_S3 = c(intercept = 5.2137092, pl_perc = -0.4230115)
  )
)

#Formula to compute transtion probabilities as a function of PL_perc
calc_probabilities = function(pl_perc, coeffs) {
  log_odds <- sapply(coeffs, function(coef) coef["intercept"] + coef["pl_perc"] * pl_perc)
  exp_odds <- exp(log_odds)
  probabilities <- exp_odds / sum(exp_odds)
  return(probabilities)
}

pl_perc_values = seq(0, 1, by = 0.05)
transition_results <- list()

#Repeat computations for each starting state
for (state in names(coefficients)) {
  coeffs <- coefficients[[state]]
  
  
  state_results = t(sapply(pl_perc_values, function(pl) calc_probabilities(pl, coeffs)))
  
  
  transition_results[[state]] = data.frame(
    PL_perc = pl_perc_values,
    S1 = state_results[, 1], 
    S2 = state_results[, 2], 
    S3 = state_results[, 3]  
  )
}

final_transition_results = bind_rows(
  lapply(names(transition_results), function(state) {
    transition_results[[state]] %>% mutate(Start_State = state)
  })
)

final_transition_results_long = final_transition_results %>%
  pivot_longer(cols = c(S1, S2, S3), names_to = "Transition_State", values_to = "Probability")

#Compute the average percentage of private label items at the end of the year for each class
#Use od November instead of December since the last month's behaviours are influenced by Chrismast period
#Crated subset with november observations, distinguishing according to the state
november_state_1  = full_tickets %>%
  filter(month == 11 & state == 1)

november_state_2 <- full_tickets %>%
  filter(month == 11 & state == 2)

november_state_3 <- full_tickets %>%
  filter(month == 11 & state == 3)

#Avg_PL_perc of each class during November
november_state_1$avg_PL=sum(november_state_1$total_number_item_PL, na.rm = TRUE)/sum(november_state_1$total_items,na.rm = TRUE)
november_state_2$avg_PL=sum(november_state_2$total_number_item_PL,na.rm = TRUE)/sum(november_state_2$total_items,na.rm = TRUE)
november_state_3$avg_PL=sum(november_state_3$total_number_item_PL,na.rm = TRUE)/sum(november_state_3$total_items,na.rm = TRUE)


#Gropu avg_PL_perc values (report first since there is a unique value in the whole dataset, representing the mean of the whole sample )
avg_PL_values = data.frame(
  Start_State = c("S1", "S2", "S3"),
  avg_PL = c(
    first(november_state_1$avg_PL), 
    first(november_state_2$avg_PL),
    first(november_state_3$avg_PL)  
  )
)


ggplot(filtered_results, aes(x = PL_perc, y = Probability, color = Transition_State)) +
  geom_line(size = 1.2) +
  facet_wrap(~ Start_State, ncol = 3, labeller = labeller(Start_State = c(
    S1 = "Starting from State 1",
    S2 = "Starting from State 2",
    S3 = "Starting from State 3"
  ))) +
  
  geom_vline(data = avg_PL_values, aes(xintercept = avg_PL), linetype = "dashed", color = "black") +
  labs(
    title = "Transition Probabilities by Starting State and PL_perc",
    x = "PL_perc",
    y = "Probability of Transition",
    color = "To State"
  ) +
  theme_minimal() +
  theme(
    strip.text = element_text(size = 12, face = "bold"),
    plot.title = element_text(size = 14, face = "bold"),
    axis.title = element_text(size = 12),
    axis.text = element_text(size = 10),
    legend.position = "bottom"
  )




