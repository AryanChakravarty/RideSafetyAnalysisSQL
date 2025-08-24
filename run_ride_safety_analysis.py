import sqlite3
import pandas as pd
import os

def setup_database():
    """Set up SQLite database and import CSV data"""
    print("Setting up database...")
    
    # Read the CSV file
    try:
        df = pd.read_csv('ride_safety_dataset.csv')
        print(f"✓ CSV loaded successfully: {len(df)} records")
    except FileNotFoundError:
        print("❌ Error: ride_safety_dataset.csv not found in current directory")
        return None
    
    # Create SQLite database
    conn = sqlite3.connect('ride_safety.db')
    
    # Write data to SQLite
    df.to_sql('ride_safety_data', conn, if_exists='replace', index=False)
    print("✓ Data imported to SQLite database")
    
    return conn

def run_analysis(conn):
    """Run the SQL analysis queries"""
    print("\nRunning analysis queries...")
    cursor = conn.cursor()
    
    # Query 1: Data quality assessment
    print("\n1. Data Quality Assessment:")
    cursor.execute("""
        SELECT 
            COUNT(*) as total_records,
            COUNT(DISTINCT City) as cities_covered,
            COUNT(DISTINCT Crime_Type) as crime_types,
            ROUND((COUNT(*) - COUNT(Crime_Severity)) * 100.0 / COUNT(*), 2) as missing_severity_percent
        FROM ride_safety_data
    """)
    result = cursor.fetchone()
    print(f"   Total Records: {result[0]}")
    print(f"   Cities Covered: {result[1]}")
    print(f"   Crime Types: {result[2]}")
    print(f"   Missing Severity: {result[3]}%")
    
    # Query 2: City-wise overview
    print("\n2. City-wise Overview:")
    cursor.execute("""
        SELECT 
            City,
            COUNT(*) as total_records,
            ROUND(AVG(Crime_Severity), 2) as avg_crime_severity,
            ROUND(AVG(Driver_Rating), 2) as avg_driver_rating
        FROM ride_safety_data
        GROUP BY City
        ORDER BY total_records DESC
    """)
    results = cursor.fetchall()
    for row in results:
        print(f"   {row[0]}: {row[1]} records, Avg Severity: {row[2]}, Avg Rating: {row[3]}")
    
    # Query 3: Crime type distribution
    print("\n3. Crime Type Distribution:")
    cursor.execute("""
        SELECT 
            Crime_Type,
            COUNT(*) as incident_count,
            ROUND(AVG(Crime_Severity), 2) as avg_severity
        FROM ride_safety_data
        WHERE Crime_Type IS NOT NULL
        GROUP BY Crime_Type
        HAVING incident_count > 10
        ORDER BY avg_severity DESC
        LIMIT 5
    """)
    results = cursor.fetchall()
    for row in results:
        print(f"   {row[0]}: {row[1]} incidents, Avg Severity: {row[2]}")
    
    # Query 4: Weather impact analysis
    print("\n4. Weather Impact on Safety:")
    cursor.execute("""
        SELECT 
            Weather_Condition,
            COUNT(*) as total_incidents,
            ROUND(AVG(Crime_Severity), 2) as avg_crime_severity,
            ROUND(AVG(Weather_Visibility_KM), 2) as avg_visibility
        FROM ride_safety_data
        WHERE Weather_Condition IS NOT NULL
        GROUP BY Weather_Condition
        HAVING total_incidents > 20
        ORDER BY avg_crime_severity DESC
    """)
    results = cursor.fetchall()
    for row in results:
        print(f"   {row[0]}: {row[1]} incidents, Avg Severity: {row[2]}, Avg Visibility: {row[3]}km")
    
    # Query 5: Safety scoring (simplified version)
    print("\n5. Top 10 High-Risk Locations:")
    cursor.execute("""
        SELECT 
            City,
            Location,
            COUNT(*) as incident_count,
            ROUND(AVG(Crime_Severity), 2) as avg_severity,
            AVG(Nearby_CCTV_Cameras) as avg_cctv_coverage,
            AVG(Num_Police_Stations_Nearby) as avg_police_presence
        FROM ride_safety_data
        WHERE Crime_Severity IS NOT NULL
        GROUP BY City, Location
        HAVING incident_count > 3
        ORDER BY avg_severity DESC
        LIMIT 10
    """)
    results = cursor.fetchall()
    for row in results:
        print(f"   {row[0]} - {row[1]}: {row[2]} incidents, Severity: {row[3]}, CCTV: {row[4]:.1f}, Police: {row[5]:.1f}")
    
    # Query 6: Driver performance analysis
    print("\n6. Driver Performance by City:")
    cursor.execute("""
        SELECT 
            City,
            COUNT(*) as total_rides,
            ROUND(AVG(Driver_Rating), 2) as avg_rating,
            COUNT(CASE WHEN Ride_Cancellation_Status = 'Cancelled' THEN 1 END) as cancellations
        FROM ride_safety_data
        WHERE Ride_ID IS NOT NULL AND Driver_Rating IS NOT NULL
        GROUP BY City
        HAVING total_rides > 10
        ORDER BY avg_rating DESC
    """)
    results = cursor.fetchall()
    for row in results:
        cancellation_rate = (row[3] / row[1]) * 100
        print(f"   {row[0]}: {row[1]} rides, Avg Rating: {row[2]}, Cancellation Rate: {cancellation_rate:.1f}%")

def main():
    """Main function to run the analysis"""
    print("🚗 Ride Safety Dataset Analysis")
    print("=" * 40)
    
    # Check if CSV exists
    if not os.path.exists('ride_safety_dataset.csv'):
        print("❌ Error: Please place 'ride_safety_dataset.csv' in the same directory as this script")
        return
    
    # Setup database
    conn = setup_database()
    if conn is None:
        return
    
    try:
        # Run analysis
        run_analysis(conn)
        
        print("\n" + "=" * 40)
        print("✅ Analysis completed successfully!")
        print("📊 Database saved as 'ride_safety.db'")
        print("💡 You can now run additional custom queries on this database")
        
    except Exception as e:
        print(f"❌ Error during analysis: {e}")
    
    finally:
        conn.close()

if __name__ == "__main__":
    main() 