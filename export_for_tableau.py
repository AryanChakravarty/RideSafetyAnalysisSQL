import sqlite3
import pandas as pd
import os

def export_tableau_data():
    """Export specific queries for Tableau visualization"""
    print("Exporting data for Tableau...")
    
    # Connect to the database
    if not os.path.exists('ride_safety.db'):
        print("❌ Error: Database not found. Please run the main analysis first.")
        return
    
    conn = sqlite3.connect('ride_safety.db')
    
    try:
        # Query 1: Crime Trends Over Time (Line Chart)
        print("1. Exporting Crime Trends Over Time...")
        crime_trends = pd.read_sql_query("""
            SELECT 
                Date as incident_date,
                City as city,
                COUNT(*) as daily_incidents,
                AVG(Crime_Severity) as avg_severity,
                AVG(Police_Response_Time_Minutes) as avg_response_time
            FROM ride_safety_data
            WHERE Crime_Severity IS NOT NULL
            GROUP BY Date, City
            ORDER BY Date
        """, conn)
        crime_trends.to_csv('tableau_crime_trends.csv', index=False)
        print("   ✓ Saved: tableau_crime_trends.csv")
        
        # Query 2: Safety Scores by Location (Map/Bar Chart)
        print("2. Exporting Safety Scores by Location...")
        safety_scores = pd.read_sql_query("""
            SELECT 
                City as city,
                Location as location,
                COUNT(*) as incident_count,
                AVG(Crime_Severity) as avg_crime_severity,
                AVG(Nearby_CCTV_Cameras) as avg_cctv_coverage,
                AVG(Num_Police_Stations_Nearby) as avg_police_presence,
                AVG(Traffic_Congestion_Level) as avg_congestion,
                AVG(Latitude) as latitude,
                AVG(Longitude) as longitude
            FROM ride_safety_data
            WHERE Crime_Severity IS NOT NULL
            GROUP BY City, Location
            HAVING incident_count > 2
        """, conn)
        safety_scores.to_csv('tableau_safety_scores.csv', index=False)
        print("   ✓ Saved: tableau_safety_scores.csv")
        
        # Query 3: Weather Impact Analysis (Heatmap/Bar Chart)
        print("3. Exporting Weather Impact Analysis...")
        weather_impact = pd.read_sql_query("""
            SELECT 
                Weather_Condition as weather_condition,
                City as city,
                COUNT(*) as total_incidents,
                AVG(Crime_Severity) as avg_crime_severity,
                AVG(Weather_Visibility_KM) as avg_visibility,
                AVG(Traffic_Congestion_Level) as avg_congestion,
                AVG(Weather_Temperature_C) as avg_temperature,
                AVG("Weather_Humidity_%") as avg_humidity
            FROM ride_safety_data
            WHERE Weather_Condition IS NOT NULL
            GROUP BY Weather_Condition, City
            HAVING total_incidents > 10
        """, conn)
        weather_impact.to_csv('tableau_weather_impact.csv', index=False)
        print("   ✓ Saved: tableau_weather_impact.csv")
        
        # Query 4: Driver Performance vs Safety (Scatter Plot)
        print("4. Exporting Driver Performance vs Safety...")
        driver_safety = pd.read_sql_query("""
            SELECT 
                City as city,
                Pickup_Location as pickup_location,
                COUNT(*) as total_rides,
                AVG(Driver_Rating) as avg_driver_rating,
                AVG(Ride_Fare_INR) as avg_fare,
                AVG(Ride_Duration_Minutes) as avg_duration,
                COUNT(CASE WHEN Ride_Cancellation_Status = 'Cancelled' THEN 1 END) as cancellations,
                (SELECT AVG(Crime_Severity) 
                 FROM ride_safety_data r2 
                 WHERE r2.City = ride_safety_data.City 
                 AND r2.Location = ride_safety_data.Pickup_Location) as location_crime_severity,
                AVG(Nearby_CCTV_Cameras) as avg_cctv_coverage,
                AVG(Num_Police_Stations_Nearby) as avg_police_presence
            FROM ride_safety_data
            WHERE Ride_ID IS NOT NULL
            AND Driver_Rating IS NOT NULL
            GROUP BY City, Pickup_Location
            HAVING total_rides > 5
        """, conn)
        driver_safety.to_csv('tableau_driver_safety.csv', index=False)
        print("   ✓ Saved: tableau_driver_safety.csv")
        
        print("\n✅ All data exported successfully for Tableau!")
        print("\n📊 Files created:")
        print("   • tableau_crime_trends.csv - For time series analysis")
        print("   • tableau_safety_scores.csv - For location-based analysis")
        print("   • tableau_weather_impact.csv - For weather correlation")
        print("   • tableau_driver_safety.csv - For driver performance analysis")
        
    except Exception as e:
        print(f"❌ Error: {e}")
    
    finally:
        conn.close()

if __name__ == "__main__":
    export_tableau_data() 