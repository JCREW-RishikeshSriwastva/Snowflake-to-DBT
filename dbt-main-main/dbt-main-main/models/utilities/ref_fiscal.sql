WITH fiscal_periods AS (

    {{ dbt_date.get_fiscal_periods(ref('ref_dates'), year_end_month=1, week_start_day=0, shift_year=1) }}

),

fiscal_start_dates AS (
    SELECT
        fiscal_year_number,
        MIN(week_start_date) AS fiscal_start_date,
        ROW_NUMBER() OVER (ORDER BY fiscal_year_number) AS year_counter
    FROM fiscal_periods
    WHERE fiscal_week_of_year = 1
    GROUP BY 1
),

period_start_dates AS (
    SELECT
        fiscal_year_number,
        fiscal_period_number,
        MIN(week_start_date) AS fiscal_period_start_date,
        MAX(week_end_date) AS fiscal_period_end_date,
        ROW_NUMBER() OVER (ORDER BY fiscal_year_number, fiscal_period_number) AS period_counter
    FROM fiscal_periods
    GROUP BY 1, 2
),

quarter_start_dates AS (
    SELECT
        fiscal_year_number,
        fiscal_quarter_number,
        MIN(week_start_date) AS fiscal_quarter_start_date,
        ROW_NUMBER() OVER (ORDER BY fiscal_year_number, fiscal_quarter_number) AS quarter_counter
    FROM fiscal_periods
    GROUP BY 1, 2
)

SELECT

    fp.date_day,
    fp.fiscal_year_number,
    fp.week_start_date,
    fp.week_end_date,
    fp.fiscal_week_of_year,
    fp.fiscal_week_of_period,
    fp.fiscal_period_number,
    fp.fiscal_quarter_number,
    fp.fiscal_period_of_quarter,
    fsd.fiscal_start_date,
    fsd.year_counter,
    psd.fiscal_period_start_date,
    psd.fiscal_period_end_date,
    psd.period_counter,
    qsd.fiscal_quarter_start_date,
    qsd.quarter_counter,
    (fp.date_day - fsd.fiscal_start_date + 1) AS fiscal_day_of_year,
    (fp.date_day - psd.fiscal_period_start_date + 1) AS fiscal_day_of_period,
    (fp.date_day - qsd.fiscal_quarter_start_date + 1) AS fiscal_day_of_quarter,
    ROW_NUMBER() OVER (ORDER BY fp.date_day) AS day_counter

FROM fiscal_periods AS fp
INNER JOIN fiscal_start_dates AS fsd ON fp.fiscal_year_number = fsd.fiscal_year_number
INNER JOIN period_start_dates AS psd
    ON fp.fiscal_year_number = psd.fiscal_year_number AND fp.fiscal_period_number = psd.fiscal_period_number
INNER JOIN quarter_start_dates AS qsd
    ON fp.fiscal_year_number = qsd.fiscal_year_number AND fp.fiscal_quarter_number = qsd.fiscal_quarter_number
ORDER BY 1
