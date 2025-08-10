#!/usr/bin/env python3

import os
import sys
import time
import json
import subprocess
from datetime import datetime, timezone
from minio import Minio
from minio.error import S3Error

def connect_to_minio():
    """Connect to MinIO server using environment variables or defaults"""
    endpoint = os.getenv('MINIO_ENDPOINT', 'localhost:9000')
    access_key = os.getenv('MINIO_ACCESS_KEY', 'minioadmin')
    secret_key = os.getenv('MINIO_SECRET_KEY', 'minioadmin')
    secure = os.getenv('MINIO_SECURE', 'false').lower() == 'true'
    
    client = Minio(
        endpoint,
        access_key=access_key,
        secret_key=secret_key,
        secure=secure
    )
    
    return client

def enumerate_files(client):
    """Enumerate all files in all buckets"""
    try:
        buckets = client.list_buckets()
        
        for bucket in buckets:
            bucket_name = bucket.name
            
            try:
                objects = list(client.list_objects(bucket_name, recursive=True))
                
                if objects:
                    for obj in objects:
                        size_str = f"{obj.size:>8}"
                        date_str = obj.last_modified.strftime("%b %d %H:%M")
                        filename = obj.object_name.split('/')[-1]
                        # Extract request ID from filename for upstream correlation
                        request_id = filename.split('-', 3)[-1].replace('.json', '') if '-' in filename else filename[:8]
                        print(f"{size_str} {date_str} {request_id}")
                        
            except S3Error as err:
                print(f"ls: cannot access '{bucket_name}': {err}")
        
    except S3Error as err:
        print(f"ls: {err}")

def watch_mode(client, interval=5):
    """Watch mode - continuously enumerate files"""
    print(f"Starting watch mode (refresh every {interval}s). Press Ctrl+C to stop.\n")
    
    try:
        while True:
            print(f"=== Wiretaps {time.strftime('%H:%M:%S')} ===")
            
            enumerate_files(client)
            
            print(f"\nNext refresh in {interval} seconds...")
            time.sleep(interval)
            
    except KeyboardInterrupt:
        print("\nWatch mode stopped.")

def find_and_display_object(client, guid):
    """Find and display object content by GUID"""
    try:
        buckets = client.list_buckets()
        
        for bucket in buckets:
            bucket_name = bucket.name
            
            try:
                objects = list(client.list_objects(bucket_name, recursive=True))
                
                for obj in objects:
                    filename = obj.object_name.split('/')[-1]
                    # Extract request ID from filename for comparison
                    request_id = filename.split('-', 3)[-1].replace('.json', '') if '-' in filename else filename[:8]
                    
                    # Check if GUID matches
                    if guid in filename or filename.startswith(guid) or request_id == guid:
                        print(f"Found: {obj.object_name} (size: {obj.size} bytes)")
                        print("=" * 60)
                        
                        # Get and display the object content
                        response = client.get_object(bucket_name, obj.object_name)
                        content = response.read().decode('utf-8')
                        
                        # Try to format as JSON if possible
                        try:
                            parsed = json.loads(content)
                            print(json.dumps(parsed, indent=2))
                        except json.JSONDecodeError:
                            # If not JSON, display as-is
                            print(content)
                        
                        response.close()
                        return True
                        
            except S3Error as err:
                continue
        
        print(f"No object found with GUID: {guid}")
        return False
        
    except S3Error as err:
        print(f"MinIO Error: {err}")
        return False

def upload_summary_to_minio(client, response_id):
    """Generate summary and upload to MinIO"""
    
    bucket_name = 'llm-logs'
    
    # Generate summary using claude
    try:
        cmd = [
            'claude', '-p', 
            f'make wiretap {response_id} and summarise conversation',
            '--output-format', 'json'
        ]
        result = subprocess.run(cmd, capture_output=True, text=True, check=True)
        summary_json = result.stdout
        
        # Validate JSON
        summary_data = json.loads(summary_json)
        
    except subprocess.CalledProcessError as e:
        print(f"Error generating summary: {e}", file=sys.stderr)
        return False
    except json.JSONDecodeError as e:
        print(f"Error parsing summary JSON: {e}", file=sys.stderr)
        return False
    
    # Create S3 key for summary
    timestamp = datetime.now(timezone.utc)
    year = timestamp.year
    month = f"{timestamp.month:02d}"
    day = f"{timestamp.day:02d}"
    hour = f"{timestamp.hour:02d}"
    
    s3_key = f"summaries/year={year}/month={month}/day={day}/hour={hour}/summary-{response_id}.json"
    
    # Upload to MinIO
    try:
        from io import BytesIO
        data_bytes = summary_json.encode('utf-8')
        data_stream = BytesIO(data_bytes)
        
        client.put_object(
            bucket_name,
            s3_key,
            data_stream,
            length=len(data_bytes),
            content_type='application/json',
            metadata={
                'x-summary-for': response_id,
                'x-generated-at': timestamp.isoformat()
            }
        )
        
        print(f"Summary uploaded to MinIO: {s3_key}")
        return True
        
    except S3Error as e:
        print(f"Error uploading to MinIO: {e}", file=sys.stderr)
        return False

def get_latest_summary(client):
    """Get and display the most recent summary"""
    try:
        # List all summary files
        objects = list(client.list_objects('llm-logs', prefix='summaries/', recursive=True))
        
        if not objects:
            print("No summary files found")
            return False
        
        # Sort by last modified time, most recent first
        latest_summary = max(objects, key=lambda x: x.last_modified)
        
        print(f"Most recent summary: {latest_summary.object_name}")
        print(f"Size: {latest_summary.size} bytes")
        print(f"Last modified: {latest_summary.last_modified}")
        print("=" * 60)
        
        # Get and display the content
        response = client.get_object('llm-logs', latest_summary.object_name)
        content = response.read().decode('utf-8')
        
        # Try to format as JSON if possible
        try:
            import json
            parsed = json.loads(content)
            print(json.dumps(parsed, indent=2))
        except json.JSONDecodeError:
            # If not JSON, display as-is
            print(content)
        
        response.close()
        return True
        
    except Exception as err:
        print(f"Error getting latest summary: {err}")
        return False

def main():
    """Main function"""
    try:
        client = connect_to_minio()
        
        # Test connection
        client.list_buckets()
        
        # Check if we should get the latest summary
        if '--get-latest-summary' in sys.argv:
            if not get_latest_summary(client):
                sys.exit(1)
            return
        
        # Check if we should generate and upload a summary
        if '--summary' in sys.argv:
            try:
                idx = sys.argv.index('--summary')
                response_id = sys.argv[idx + 1]
                if not upload_summary_to_minio(client, response_id):
                    sys.exit(1)
                return
            except (IndexError, ValueError):
                print("Usage: --summary <response_id>")
                sys.exit(1)
        
        # Check if we should display a specific GUID
        if '--get' in sys.argv:
            try:
                idx = sys.argv.index('--get')
                guid = sys.argv[idx + 1]
                if not find_and_display_object(client, guid):
                    sys.exit(1)
                return
            except (IndexError, ValueError):
                print("Usage: --get <guid>")
                sys.exit(1)
        
        # Check if a GUID was passed as the first argument (for make wiretap compatibility)
        if len(sys.argv) > 1 and not sys.argv[1].startswith('-'):
            guid = sys.argv[1]
            if not find_and_display_object(client, guid):
                sys.exit(1)
            return
        
        # Check if we should run in watch mode
        if '--watch' in sys.argv or '-w' in sys.argv:
            interval = 5
            if '--interval' in sys.argv:
                try:
                    idx = sys.argv.index('--interval')
                    interval = int(sys.argv[idx + 1])
                except (IndexError, ValueError):
                    print("Invalid interval value, using default (5s)")
            watch_mode(client, interval)
        else:
            enumerate_files(client)
            
    except S3Error as err:
        print(f"MinIO Error: {err}")
    except Exception as err:
        print(f"Error: {err}")

if __name__ == "__main__":
    import sys
    main()