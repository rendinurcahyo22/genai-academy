-- ==========================================
-- GenAI Academy Hackathon BigQuery ML Queries
-- Date: May 31 - June 1, 2026
-- ==========================================

-- 1. Create Remote Model for Multimodal Embeddings (Vertex AI Connection)
CREATE OR REPLACE MODEL housing_dataset.multimodal_embedding_model
REMOTE WITH CONNECTION DEFAULT
OPTIONS (ENDPOINT = 'multimodalembedding@001');


-- 2. Train KMeans Clustering Model & Register to Vertex AI Model Registry
CREATE OR REPLACE MODEL `housing_dataset.kmeans_clustering_model`
OPTIONS(model_type='KMEANS', num_clusters=3,
        model_registry = 'VERTEX_AI', VERTEX_AI_MODEL_ID = 'housing_clustering') AS
SELECT
  price,
  sq_ft,
  year_built,
  number_of_rooms,
  number_of_baths,
  acre_lot,
  property_age,
  near_water,
  number_windows
FROM
  `housing_dataset.listings_multimodal`;


-- 3. Run Time-Series Forecasting using AI.FORECAST
WITH top_term AS (
  SELECT term
  FROM `bigquery-public-data.google_trends.international_top_terms`
  WHERE refresh_date = DATE_SUB(CURRENT_DATE(), INTERVAL 1 DAY)
    AND country_code = 'GB'
    AND LOWER(region_name) = 'england'
  ORDER BY rank ASC
  LIMIT 1
),
historical_series AS (
  SELECT
    itt.week,
    AVG(itt.score) AS avg_score
  FROM
    `bigquery-public-data.google_trends.international_top_terms` AS itt
  CROSS JOIN top_term
  WHERE
    itt.term = top_term.term
    AND itt.country_code = 'GB'
    AND LOWER(itt.region_name) = 'england'
    -- Using a specific refresh_date to get the historical series for this term snapshot
    AND itt.refresh_date = DATE_SUB(CURRENT_DATE(), INTERVAL 1 DAY)
    AND itt.week < DATE_TRUNC(CURRENT_DATE(), WEEK)
  GROUP BY
    itt.week
)
SELECT
  *
FROM
  AI.FORECAST(
    TABLE historical_series,
    data_col => 'avg_score',
    timestamp_col => 'week',
    horizon => 13,
    output_historical_time_series => TRUE
  )
ORDER BY
  time_series_timestamp ASC;
