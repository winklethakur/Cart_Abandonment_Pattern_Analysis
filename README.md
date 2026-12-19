# Cart Abandonment Pattern Analysis

*An end to end analysis of shopper behaviour in an e-commerce checkout, built with SQL Server and Power BI.*

![Home page of the Power BI dashboard](Images/home.png)

---

## Project Overview

Shoppers browse products, add items to their cart and start checkout, but most never complete a purchase. This project finds where in that journey the losses happen, which segments are most affected, and what a product team should look at first.

I took raw Google Analytics 4 event data, cleaned and structured it in SQL Server, and built a four page interactive Power BI dashboard: a home page and three report pages, one for each group of business questions.

| Measure | Value |
|---|---|
| Sessions analysed | 77,318 |
| Sessions that added to cart | 15,188 |
| Sessions that purchased | 4,848 |
| Cart abandonment | 81.2% |
| Product viewers who purchased | 6.3% |

---

## Business Problem

The e-commerce business has a gap between customer shopping activity and completed purchases. Customers browse products, add items to their carts and start checkout, but a large share do not complete the transaction. The product team does not know where customers abandon the journey, which segments are most affected, or which part of checkout needs improvement first.

The objective is to find the main abandonment patterns and give clear, prioritised actions to improve purchase conversion.

## Business Questions

1. Where in the customer purchase journey are we losing the most customers?
2. How does customer purchase behaviour differ across devices, and which device has the highest checkout abandonment?
3. Which product categories attract the most shopping interest but generate the lowest purchase conversion?
4. At what time of day do customers show the highest shopping activity, and when does purchase abandonment peak?
5. Which checkout stage, device and product category combination should the product team prioritise fixing first?

---

## Key Findings

- **Q1, funnel:** After a shopper adds to cart, **Cart to Checkout** is the biggest loss (60.8%, 9,227 sessions). View to Cart is larger (80.3%) but is mostly browsing. Only 6.3% of product viewers purchase.
- **Q2, device:** Desktop has the highest checkout abandonment (57.0%), but all three devices are within 1.5 points of each other, so no device needs its own fix.
- **Q3, category:** **Hats** show the strongest intent (40.6% add-to-cart rate) but the worst follow-through (86.7% of those carts end without a purchase). **Bags** have the lowest add-to-cart rate (17.6%).
- **Q4, time:** Views and purchases peak at 05:00 UTC, and cart abandonment peaks at 11:00 UTC (84.1%). The whole range is under seven points, so time of day is not a priority.
- **Q5, priority:** Fix **Cart to Checkout** first. The largest single combination is **Men's / Unisex on desktop** (1,106 sessions lost at that stage). Hats at Shipping to Payment is a second signal that needs checking.

---

## Dashboard

### Funnel & Device Analysis (Q1, Q2)

![Funnel drop-off by stage](Images/page1_stage.png)

![Funnel behaviour by device](Images/page1_device.png)

<details>
<summary>Funnel and device numbers</summary>

| Stage | Sessions reaching it | Drop-off from previous stage | Sessions lost |
|---|---|---|---|
| View product | 77,020 | | |
| Add to cart | 15,188 | 80.3% | 61,847 |
| Begin checkout | 11,106 | 60.8% | 9,227 |
| Add shipping info | 11,105 | 0.0% | 2 |
| Add payment info | 6,815 | 38.7% | 4,293 |
| Purchase | 4,848 | 28.9% | 1,970 |

| Device | Product view sessions | Add-to-cart rate | Checkout abandonment | Purchase conversion |
|---|---|---|---|---|
| Desktop | 44,819 | 19.5% | 57.0% | 6.1% |
| Mobile | 30,501 | 19.8% | 55.5% | 6.5% |
| Tablet | 1,700 | 18.8% | 56.7% | 6.1% |

Drop-off counts only sessions that reached both stages. Tablet has few checkout sessions, so its rate is uncertain.

</details>

### Category & Time Analysis (Q3, Q4)

![Category view](Images/page2_category.png)

![Hourly view](Images/page2_hour.png)

<details>
<summary>Category numbers (top five by views)</summary>

| Category | Views | Cart sessions | Add-to-cart rate | Cart abandonment |
|---|---|---|---|---|
| Men's / Unisex | 13,672 | 3,379 | 24.7% | 70.4% |
| Apparel | 6,548 | 1,255 | 19.1% | 81.0% |
| Hats | 6,226 | 2,533 | 40.6% | 86.7% |
| Drinkware | 5,382 | 1,519 | 28.2% | 63.7% |
| Bags | 4,796 | 843 | 17.6% | 69.3% |

Sale and New are excluded because they are promotional labels, not product types. Hours show when the session started, in UTC.

</details>

### Priority Analysis (Q5)

![Priority analysis](Images/page3_priority.png)

<details>
<summary>Largest stage, device and category combinations</summary>

| Stage | Device | Category | Sessions lost |
|---|---|---|---|
| Cart to Checkout | Desktop | Men's / Unisex | 1,106 |
| Cart to Checkout | Mobile | Men's / Unisex | 806 |
| Shipping to Payment | Desktop | Hats | 631 |
| Cart to Checkout | Desktop | Hats | 598 |
| Cart to Checkout | Desktop | Apparel | 512 |
| Shipping to Payment | Mobile | Hats | 424 |

Cart to Checkout loses 9,227 sessions in total (5,364 desktop, 3,672 mobile, 191 tablet). Ranking by sessions lost, not by percentage alone, keeps the focus on problems that affect the most shoppers. The Hats pattern at Shipping to Payment (against 43 and 34 for Apparel) should be checked in the data before it is treated as a real checkout problem.

</details>

---

## Recommendations

These are ideas to test, not proven causes. The data shows where shoppers leave, not why.

1. **Cart to Checkout:** Check what shoppers see before they begin checkout, such as shipping cost visibility, forced sign-in and cart design, and test the most likely cause.
2. **Hats at Shipping to Payment:** Confirm the pattern is real, then look at shipping options, costs and delivery messages.
3. **Men's / Unisex on desktop:** Start here when testing cart and checkout changes, because it has the most lost sessions.
4. **Device fixes:** Do not build device specific fixes, because device rates are too close to justify them.
5. **Time of day:** Do not schedule work around it, because hourly variation is small.

---

## Data and Tools

**Data:** the Google Analytics 4 sample e-commerce dataset (Google Merchandise Store), publicly available in BigQuery, covering November 2020 to January 2021. I extracted nine columns (`event_date`, `event_timestamp`, `event_name`, `user_pseudo_id`, `session_id`, `device_category`, `page_location`, `item_category`, `transaction_id`), giving 522,681 event rows and 77,318 sessions. The raw data is not included here, so see Google's documentation for the dataset and its terms.

| Tool | Purpose |
|---|---|
| SQL Server and SSMS | Cleaning, validation, session level tables and category mapping |
| Power BI Desktop and DAX | Interactive dashboard, funnel, device, category and hour measures |

**Approach:** cleaned and validated the events in SQL, built one row per session with a flag for each funnel event, mapped raw category paths to clean category names, then modelled sessions and categories in Power BI with a shared session key.

## Key Definitions

| Metric | Meaning |
|---|---|
| **Session** | One visit, identified by the user ID and session ID |
| **Cart abandonment %** | Sessions that added to cart and did not purchase |
| **Checkout abandonment %** | Sessions that began checkout and did not purchase |
| **Purchase conversion %** | Purchase sessions as a share of all sessions |
| **Add-to-cart rate** | Share of sessions that add an item to the cart (by category: of sessions that viewed it) |
| **Drop-off %** | Share of sessions lost between two funnel stages, counting sessions that reached both |
| **Sessions lost** | Sessions that reached one stage but not the next |

---

## Limitations

- **Short time period:** The data covers only November to January, a busy shopping season, so results may differ in other months.
- **No sales values:** Problems are ranked by the number of sessions lost, not by money lost.
- **Overstated abandonment:** A shopper who adds to cart on one day and buys on another day is counted as abandoning.
- **Missing events:** 5,145 sessions start checkout without adding to cart in that visit, and about 813 purchases have no transaction ID.
- **Category matching:** Purchases cannot be matched to categories, so category results mean "added this category and bought something".
- **Hour definition:** Hours are session start times in UTC, not the shopper's local time.
- **Unknown causes:** The data shows where shoppers leave, not why.

---

## Repository Structure

```
Cart_Abandonment_Analysis/
├── README.md
├── SQL/
│   └── cart_abandonment_analysis.sql
├── PowerBI/
│   └── Cart Abandonment Pattern Dashboard.pbix
└── Images/
    ├── home.png
    ├── page1_stage.png
    ├── page1_device.png
    ├── page2_category.png
    ├── page2_hour.png
    └── page3_priority.png
```

## How to Reproduce This Project

1. Export the nine columns listed above from the GA4 sample dataset and load them into SQL Server as `cart_abandonment_raw` in a database named `cart_abandonment`.
2. Run `SQL/cart_abandonment_analysis.sql` in order. It creates the cleaned, prepared, session and category tables.
3. Open the Power BI file in `PowerBI/`, point its data source to your SQL Server tables (`cart_abandonment_sessions` and `cart_abandonment_session_categories`), and refresh.

---

## Connect

**GitHub:** [winklethakur](https://github.com/winklethakur) | **LinkedIn:** [winkle-data-scientist](https://www.linkedin.com/in/winkle-data-scientist)