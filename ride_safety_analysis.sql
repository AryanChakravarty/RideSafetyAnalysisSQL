

USE ride_safety_db;

-- Create optimized indexes for better performance
CREATE INDEX IF NOT EXISTS idx_city_date ON ride_safety_data(city, incident_date);
CREATE INDEX IF NOT EXISTS idx_location_crime ON ride_safety_data(location, city, crime_type);
CREATE INDEX IF NOT EXISTS idx_ride_analysis ON ride_safety_data(ride_id, city, driver_rating);

-- Data quality check
SELECT 
    'DATA QUALITY ASSESSMENT' as analysis_type,
    COUNT(*) as total_records,
    COUNT(DISTINCT city) as cities_covered,
    COUNT(DISTINCT crime_type) as crime_types,
    COUNT(DISTINCT weather_condition) as weather_conditions,
    ROUND((COUNT(*) - COUNT(crime_severity)) * 100.0 / COUNT(*), 2) as missing_severity_percent,
    ROUND((COUNT(*) - COUNT(driver_rating)) * 100.0 / COUNT(*), 2) as missing_rating_percent
FROM ride_safety_data;

-- City-wise overview
SELECT 
    city,
    COUNT(*) as total_records,
    COUNT(DISTINCT crime_id) as crime_incidents,
    COUNT(DISTINCT ride_id) as ride_records,
    ROUND(AVG(crime_severity), 2) as avg_crime_severity,
    ROUND(AVG(driver_rating), 2) as avg_driver_rating,
    ROUND(AVG(congestion_level), 2) as avg_congestion
FROM ride_safety_data
GROUP BY city
ORDER BY total_records DESC;

-- Crime type distribution with severity analysis
SELECT 
    crime_type,
    COUNT(*) as incident_count,
    ROUND(AVG(crime_severity), 2) as avg_severity,
    ROUND(AVG(police_response_time_minutes), 2) as avg_response_time,
    SUM(CASE WHEN resolved = 1 THEN 1 ELSE 0 END) as resolved_count,
    ROUND(
        (SUM(CASE WHEN resolved = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*)), 2
    ) as resolution_rate
FROM ride_safety_data
WHERE crime_type IS NOT NULL
GROUP BY crime_type
HAVING incident_count > 10
ORDER BY avg_severity DESC;

-- Weather impact on safety
SELECT 
    weather_condition,
    COUNT(*) as total_incidents,
    ROUND(AVG(crime_severity), 2) as avg_crime_severity,
    ROUND(AVG(visibility_km), 2) as avg_visibility,
    ROUND(AVG(congestion_level), 2) as avg_congestion,
    COUNT(CASE WHEN crime_severity >= 7 THEN 1 END) as high_severity_count
FROM ride_safety_data
WHERE weather_condition IS NOT NULL
GROUP BY weather_condition
HAVING total_incidents > 20
ORDER BY avg_crime_severity DESC;

-- Location-based safety analysis using self-join
SELECT 
    r1.city,
    r1.location,
    COUNT(r1.crime_id) as incident_count,
    ROUND(AVG(r1.crime_severity), 2) as avg_severity,
    ROUND(AVG(r1.police_response_time_minutes), 2) as avg_response_time,
    AVG(r1.cctv_cameras) as avg_cctv_coverage,
    AVG(r1.police_stations_nearby) as avg_police_presence,
    -- Compare with city average
    ROUND(
        (AVG(r1.crime_severity) - (
            SELECT AVG(crime_severity) 
            FROM ride_safety_data r2 
            WHERE r2.city = r1.city
        )) * 100.0 / (
            SELECT AVG(crime_severity) 
            FROM ride_safety_data r2 
            WHERE r2.city = r1.city
        ), 2
    ) as severity_deviation_percent
FROM ride_safety_data r1
WHERE r1.crime_severity IS NOT NULL
GROUP BY r1.city, r1.location
HAVING incident_count > 3
ORDER BY r1.city, avg_severity DESC;

-- Driver performance correlation with safety factors
SELECT 
    city,
    pickup_location,
    COUNT(*) as total_rides,
    ROUND(AVG(driver_rating), 2) as avg_driver_rating,
    ROUND(AVG(ride_fare_inr), 2) as avg_fare,
    COUNT(CASE WHEN cancellation_status = 'Cancelled' THEN 1 END) as cancellations,
    -- Safety correlation
    (SELECT AVG(crime_severity) 
     FROM ride_safety_data r2 
     WHERE r2.city = ride_safety_data.city 
     AND r2.location = ride_safety_data.pickup_location) as location_crime_severity,
    CASE 
        WHEN AVG(driver_rating) >= 4.5 THEN 'Excellent'
        WHEN AVG(driver_rating) >= 4.0 THEN 'Good'
        WHEN AVG(driver_rating) >= 3.5 THEN 'Average'
        ELSE 'Poor'
    END as performance_category
FROM ride_safety_data
WHERE ride_id IS NOT NULL
AND driver_rating IS NOT NULL
GROUP BY city, pickup_location
HAVING total_rides > 5
ORDER BY avg_driver_rating DESC;

-- Time-based pattern analysis
SELECT 
    time_of_day,
    COUNT(*) as total_incidents,
    ROUND(AVG(crime_severity), 2) as avg_crime_severity,
    ROUND(AVG(congestion_level), 2) as avg_congestion,
    COUNT(CASE WHEN weather_condition IN ('Rainy', 'Foggy') THEN 1 END) as adverse_weather_incidents,
    ROUND(
        (COUNT(CASE WHEN weather_condition IN ('Rainy', 'Foggy') THEN 1 END) * 100.0 / COUNT(*)), 2
    ) as adverse_weather_percentage
FROM ride_safety_data
WHERE time_of_day IS NOT NULL
GROUP BY time_of_day
ORDER BY avg_crime_severity DESC;

-- Crime trend analysis with moving averages
WITH crime_trends AS (
    SELECT 
        city,
        incident_date,
        COUNT(*) as daily_incidents,
        AVG(crime_severity) as daily_avg_severity,
        AVG(police_response_time_minutes) as daily_avg_response_time
    FROM ride_safety_data
    WHERE crime_severity IS NOT NULL
    GROUP BY city, incident_date
),
trend_analysis AS (
    SELECT 
        city,
        incident_date,
        daily_incidents,
        daily_avg_severity,
        daily_avg_response_time,
        -- Moving averages for trend detection
        AVG(daily_incidents) OVER (
            PARTITION BY city 
            ORDER BY incident_date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) as moving_avg_incidents_7_days,
        AVG(daily_avg_severity) OVER (
            PARTITION BY city 
            ORDER BY incident_date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) as moving_avg_severity_7_days,
        -- Trend indicators
        LAG(daily_incidents, 1) OVER (PARTITION BY city ORDER BY incident_date) as prev_day_incidents,
        LAG(daily_avg_severity, 1) OVER (PARTITION BY city ORDER BY incident_date) as prev_day_severity
    FROM crime_trends
)
SELECT 
    city,
    incident_date,
    daily_incidents,
    ROUND(daily_avg_severity, 2) as daily_avg_severity,
    ROUND(moving_avg_incidents_7_days, 2) as moving_avg_incidents,
    ROUND(moving_avg_severity_7_days, 2) as moving_avg_severity,
    CASE 
        WHEN daily_incidents > moving_avg_incidents_7_days * 1.2 THEN 'Above Trend'
        WHEN daily_incidents < moving_avg_incidents_7_days * 0.8 THEN 'Below Trend'
        ELSE 'Normal Range'
    END as incident_trend,
    CASE 
        WHEN daily_avg_severity > moving_avg_severity_7_days * 1.1 THEN 'Increasing Severity'
        WHEN daily_avg_severity < moving_avg_severity_7_days * 0.9 THEN 'Decreasing Severity'
        ELSE 'Stable Severity'
    END as severity_trend
FROM trend_analysis
WHERE incident_date >= '2023-06-01'
ORDER BY city, incident_date DESC
LIMIT 50;

-- Comprehensive safety scoring system
WITH safety_metrics AS (
    SELECT 
        city,
        location,
        COUNT(*) as incident_count,
        AVG(crime_severity) as avg_crime_severity,
        AVG(police_response_time_minutes) as avg_response_time,
        AVG(cctv_cameras) as avg_cctv_coverage,
        AVG(police_stations_nearby) as avg_police_presence,
        AVG(congestion_level) as avg_congestion,
        AVG(CASE WHEN weather_condition IN ('Rainy', 'Foggy') THEN 1 ELSE 0 END) as adverse_weather_frequency
    FROM ride_safety_data
    WHERE crime_severity IS NOT NULL
    GROUP BY city, location
    HAVING incident_count > 2
),
safety_scoring AS (
    SELECT 
        *,
        -- Normalize and weight different factors
        ROUND(
            ((10 - avg_crime_severity) * 0.3 + 
             CASE 
                WHEN avg_response_time <= 15 THEN 10
                WHEN avg_response_time <= 30 THEN 8
                WHEN avg_response_time <= 45 THEN 6
                WHEN avg_response_time <= 60 THEN 4
                ELSE 2
             END * 0.2 +
             LEAST(avg_cctv_coverage / 10, 1.0) * 10 * 0.2 +
             LEAST(avg_police_presence / 10, 1.0) * 10 * 0.2 +
             (10 - avg_congestion) * 0.1), 2
        ) as safety_score
    FROM safety_metrics
)
SELECT 
    city,
    location,
    incident_count,
    ROUND(avg_crime_severity, 2) as avg_crime_severity,
    ROUND(avg_response_time, 2) as avg_response_time,
    ROUND(avg_cctv_coverage, 2) as avg_cctv_coverage,
    ROUND(avg_police_presence, 2) as avg_police_presence,
    ROUND(avg_congestion, 2) as avg_congestion,
    ROUND(adverse_weather_frequency * 100, 2) as adverse_weather_percent,
    safety_score,
    ROUND(safety_score * 10, 1) as safety_percentage,
    CASE 
        WHEN safety_score >= 8 THEN 'Very Safe'
        WHEN safety_score >= 6 THEN 'Safe'
        WHEN safety_score >= 4 THEN 'Moderate Risk'
        WHEN safety_score >= 2 THEN 'High Risk'
        ELSE 'Critical Risk'
    END as safety_category,
    ROW_NUMBER() OVER (PARTITION BY city ORDER BY safety_score DESC) as city_safety_rank
FROM safety_scoring
ORDER BY city, safety_score DESC;

-- Multi-factor risk assessment model
WITH risk_factors AS (
    SELECT 
        city,
        location,
        COUNT(*) as incident_count,
        AVG(crime_severity) as avg_crime_severity,
        AVG(cctv_cameras) as avg_cctv_coverage,
        AVG(police_stations_nearby) as avg_police_presence,
        AVG(congestion_level) as avg_congestion,
        AVG(CASE WHEN weather_condition IN ('Rainy', 'Foggy') THEN 1 ELSE 0 END) as adverse_weather_frequency,
        AVG(visibility_km) as avg_visibility
    FROM ride_safety_data
    WHERE crime_severity IS NOT NULL
    GROUP BY city, location
    HAVING incident_count > 3
),
risk_scoring AS (
    SELECT 
        *,
        -- Calculate risk score based on multiple weighted factors
        ROUND(
            (avg_crime_severity * 0.35 + 
             (10 - avg_cctv_coverage) * 0.20 + 
             (10 - avg_police_presence) * 0.20 + 
             avg_congestion * 0.15 + 
             adverse_weather_frequency * 10 * 0.10), 2
        ) as risk_score
    FROM risk_factors
)
SELECT 
    city,
    location,
    incident_count,
    ROUND(avg_crime_severity, 2) as avg_crime_severity,
    ROUND(avg_cctv_coverage, 2) as avg_cctv_coverage,
    ROUND(avg_police_presence, 2) as avg_police_presence,
    ROUND(avg_congestion, 2) as avg_congestion,
    ROUND(adverse_weather_frequency * 100, 2) as adverse_weather_percent,
    ROUND(avg_visibility, 2) as avg_visibility,
    risk_score,
    CASE 
        WHEN risk_score >= 7 THEN 'Critical Risk - Immediate Action Required'
        WHEN risk_score >= 5 THEN 'High Risk - Priority Action Required'
        WHEN risk_score >= 3 THEN 'Medium Risk - Action Required'
        WHEN risk_score >= 1 THEN 'Low Risk - Monitor Closely'
        ELSE 'Very Low Risk - Standard Monitoring'
    END as risk_level,
    -- Specific recommendations based on risk factors
    CASE 
        WHEN avg_cctv_coverage < 3 THEN 'Install additional CCTV cameras'
        WHEN avg_police_presence < 2 THEN 'Increase police presence'
        WHEN avg_response_time > 45 THEN 'Optimize police response routes'
        WHEN avg_congestion > 7 THEN 'Address traffic congestion'
        ELSE 'Current infrastructure adequate'
    END as primary_recommendation
FROM risk_scoring
ORDER BY risk_score DESC
LIMIT 25;

-- Infrastructure effectiveness analysis
SELECT 
    city,
    location,
    COUNT(*) as total_incidents,
    ROUND(AVG(crime_severity), 2) as avg_crime_severity,
    AVG(cctv_cameras) as avg_cctv_coverage,
    AVG(police_stations_nearby) as avg_police_presence,
    ROUND(AVG(police_response_time_minutes), 2) as avg_response_time,
    SUM(CASE WHEN resolved = 1 THEN 1 ELSE 0 END) as resolved_incidents,
    SUM(CASE WHEN suspect_arrested = 1 THEN 1 ELSE 0 END) as arrests_made,
    -- Effectiveness metrics
    ROUND(
        (SUM(CASE WHEN resolved = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*)), 2
    ) as resolution_rate,
    ROUND(
        (SUM(CASE WHEN suspect_arrested = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*)), 2
    ) as arrest_rate,
    -- Infrastructure effectiveness score
    ROUND(
        (resolution_rate * 0.4 + arrest_rate * 0.3 + (100 - avg_response_time * 1.5) * 0.3), 2
    ) as effectiveness_score,
    CASE 
        WHEN avg_cctv_coverage >= 5 AND avg_police_presence >= 3 THEN 'High Coverage'
        WHEN avg_cctv_coverage >= 3 AND avg_police_presence >= 2 THEN 'Medium Coverage'
        WHEN avg_cctv_coverage >= 1 AND avg_police_presence >= 1 THEN 'Low Coverage'
        ELSE 'Minimal Coverage'
    END as infrastructure_level,
    CASE 
        WHEN resolution_rate >= 80 AND arrest_rate >= 60 THEN 'Excellent'
        WHEN resolution_rate >= 60 AND arrest_rate >= 40 THEN 'Good'
        WHEN resolution_rate >= 40 AND arrest_rate >= 20 THEN 'Fair'
        ELSE 'Poor'
    END as performance_level
FROM ride_safety_data
WHERE cctv_cameras IS NOT NULL
AND police_stations_nearby IS NOT NULL
GROUP BY city, location
HAVING total_incidents > 2
ORDER BY effectiveness_score DESC;

-- Executive dashboard summary
SELECT 
    'EXECUTIVE DASHBOARD SUMMARY' as dashboard_title,
    '' as metric_name,
    '' as metric_value,
    '' as target,
    '' as status
UNION ALL
SELECT 
    'Overall Safety Performance' as dashboard_title,
    'Total Crime Incidents' as metric_name,
    COUNT(DISTINCT crime_id) as metric_value,
    'Minimize' as target,
    CASE 
        WHEN COUNT(DISTINCT crime_id) < 1000 THEN 'Good'
        WHEN COUNT(DISTINCT crime_id) < 2000 THEN 'Moderate'
        ELSE 'Concerning'
    END as status
FROM ride_safety_data
WHERE crime_id IS NOT NULL
UNION ALL
SELECT 
    'Overall Safety Performance' as dashboard_title,
    'Average Crime Severity' as metric_name,
    ROUND(AVG(crime_severity), 2) as metric_value,
    '≤5.0' as target,
    CASE 
        WHEN AVG(crime_severity) <= 5.0 THEN 'On Target'
        WHEN AVG(crime_severity) <= 7.0 THEN 'Needs Improvement'
        ELSE 'Below Target'
    END as status
FROM ride_safety_data
WHERE crime_severity IS NOT NULL
UNION ALL
SELECT 
    'Overall Safety Performance' as dashboard_title,
    'Crime Resolution Rate' as metric_name,
    ROUND(
        (COUNT(CASE WHEN resolved = 1 THEN 1 END) * 100.0 / COUNT(*)), 2
    ) as metric_value,
    '≥80%' as target,
    CASE 
        WHEN (COUNT(CASE WHEN resolved = 1 THEN 1 END) * 100.0 / COUNT(*)) >= 80 THEN 'On Target'
        WHEN (COUNT(CASE WHEN resolved = 1 THEN 1 END) * 100.0 / COUNT(*)) >= 60 THEN 'Needs Improvement'
        ELSE 'Below Target'
    END as status
FROM ride_safety_data
WHERE crime_severity IS NOT NULL
UNION ALL
SELECT 
    'Overall Safety Performance' as dashboard_title,
    'Average Police Response Time' as metric_name,
    ROUND(AVG(police_response_time_minutes), 2) as metric_value,
    '≤30 min' as target,
    CASE 
        WHEN AVG(police_response_time_minutes) <= 30 THEN 'On Target'
        WHEN AVG(police_response_time_minutes) <= 45 THEN 'Needs Improvement'
        ELSE 'Below Target'
    END as status
FROM ride_safety_data
WHERE police_response_time_minutes IS NOT NULL
UNION ALL
SELECT 
    'Overall Safety Performance' as dashboard_title,
    'Average Driver Rating' as metric_name,
    ROUND(AVG(driver_rating), 2) as metric_value,
    '≥4.0' as target,
    CASE 
        WHEN AVG(driver_rating) >= 4.0 THEN 'On Target'
        WHEN AVG(driver_rating) >= 3.5 THEN 'Needs Improvement'
        ELSE 'Below Target'
    END as status
FROM ride_safety_data
WHERE driver_rating IS NOT NULL;

-- Top priority areas for action
SELECT 
    'TOP PRIORITY AREAS FOR ACTION' as priority_title,
    city,
    location,
    COUNT(*) as incident_count,
    ROUND(AVG(crime_severity), 2) as avg_severity,
    AVG(cctv_cameras) as avg_cctv_coverage,
    AVG(police_stations_nearby) as avg_police_presence,
    ROUND(AVG(police_response_time_minutes), 2) as avg_response_time,
    CASE 
        WHEN AVG(cctv_cameras) < 3 AND COUNT(*) > 5 THEN 'Critical - CCTV & Police'
        WHEN AVG(police_stations_nearby) < 2 AND COUNT(*) > 5 THEN 'Critical - Police Presence'
        WHEN AVG(police_response_time_minutes) > 45 THEN 'High - Response Time'
        WHEN AVG(crime_severity) >= 8 THEN 'High - Crime Severity'
        ELSE 'Medium - Monitor'
    END as priority_level,
    CASE 
        WHEN AVG(cctv_cameras) < 3 THEN 'Install CCTV cameras'
        WHEN AVG(police_stations_nearby) < 2 THEN 'Increase police presence'
        WHEN AVG(police_response_time_minutes) > 45 THEN 'Optimize response routes'
        WHEN AVG(crime_severity) >= 8 THEN 'Implement crime prevention measures'
        ELSE 'Continue monitoring'
    END as recommended_action
FROM ride_safety_data
WHERE crime_severity IS NOT NULL
GROUP BY city, location
HAVING COUNT(*) > 3
ORDER BY 
    CASE 
        WHEN AVG(cctv_cameras) < 3 AND COUNT(*) > 5 THEN 1
        WHEN AVG(police_stations_nearby) < 2 AND COUNT(*) > 5 THEN 2
        WHEN AVG(police_response_time_minutes) > 45 THEN 3
        WHEN AVG(crime_severity) >= 8 THEN 4
        ELSE 5
    END,
    COUNT(*) DESC
LIMIT 15;

-- Analysis completed
SELECT 'Ride safety analysis completed successfully!' as status; 