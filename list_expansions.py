#!/usr/bin/env python3

import os
import sys
import random
from datetime import datetime, timedelta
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

def format_size(size):
    """Format file size in human-readable format with colors"""
    # Color constants
    GREEN = '\033[32m'
    YELLOW = '\033[33m'
    RED = '\033[31m'
    RESET = '\033[0m'
    
    if size < 1024:
        return f"{GREEN}{size}B{RESET}"
    elif size < 1024 * 1024:
        return f"{YELLOW}{size/1024:.1f}K{RESET}"
    else:
        return f"{RED}{size/(1024*1024):.1f}M{RESET}"

def format_time_ago(dt):
    """Format time as 'X ago' with colors"""
    BLUE = '\033[34m'
    CYAN = '\033[36m'
    MAGENTA = '\033[35m'
    RESET = '\033[0m'
    
    now = datetime.now(dt.tzinfo)
    diff = now - dt
    
    if diff < timedelta(minutes=1):
        return f"{CYAN}just now{RESET}"
    elif diff < timedelta(hours=1):
        minutes = int(diff.total_seconds() / 60)
        return f"{CYAN}{minutes}m ago{RESET}"
    elif diff < timedelta(days=1):
        hours = int(diff.total_seconds() / 3600)
        return f"{BLUE}{hours}h ago{RESET}"
    else:
        days = diff.days
        return f"{MAGENTA}{days}d ago{RESET}"

def format_expansion_id(filename):
    """Format expansion ID with colors and make it selectable"""
    BOLD = '\033[1m'
    WHITE = '\033[37m'
    RESET = '\033[0m'
    
    # Extract meaningful identifier from filename
    if '-' in filename:
        request_id = filename.split('-', 3)[-1].replace('.json', '')
    else:
        request_id = filename[:16]
    
    return f"{BOLD}{WHITE}{request_id}{RESET}"

def get_operation_menu():
    """Return available operations for each expansion"""
    GRAY = '\033[90m'
    RESET = '\033[0m'
    
    return f"{GRAY}[v]iew [s]ummary [d]elete [c]opy{RESET}"

def list_expansions_chronologically(client):
    """List all expansions from MinIO buckets in colorful, human-friendly format"""
    # Color constants
    BRIGHT_GREEN = '\033[92m'
    BRIGHT_BLUE = '\033[94m'
    BRIGHT_MAGENTA = '\033[95m'
    BOLD = '\033[1m'
    RESET = '\033[0m'
    
    # Header with Philby-style flair
    icons = ["📡", "🔍", "📊", "🗂️", "✨"]
    icon = random.choice(icons)
    
    print(f"\n{BRIGHT_MAGENTA}{BOLD}{icon} Expansions Listing{RESET}")
    print(f"{BRIGHT_BLUE}{'─' * 60}{RESET}")
    
    try:
        buckets = client.list_buckets()
        all_objects = []
        
        for bucket in buckets:
            bucket_name = bucket.name
            
            try:
                objects = list(client.list_objects(bucket_name, recursive=True))
                
                for obj in objects:
                    all_objects.append({
                        'bucket': bucket_name,
                        'object': obj,
                        'last_modified': obj.last_modified
                    })
                        
            except S3Error as err:
                print(f"{BRIGHT_MAGENTA}⚠️  Cannot access '{bucket_name}': {err}{RESET}", file=sys.stderr)
        
        # Sort all objects by last_modified timestamp (chronological order, newest first)
        all_objects.sort(key=lambda x: x['last_modified'], reverse=True)
        
        if not all_objects:
            print(f"{BRIGHT_BLUE}📭 No expansions found{RESET}")
            return
        
        # Display count
        print(f"{BRIGHT_GREEN}Found {len(all_objects)} expansions{RESET}\n")
        
        # Format output in a modern, selectable way
        for i, item in enumerate(all_objects, 1):
            obj = item['object']
            filename = obj.object_name.split('/')[-1]
            
            # Format components
            size_str = format_size(obj.size)
            time_str = format_time_ago(obj.last_modified)
            id_str = format_expansion_id(filename)
            ops_str = get_operation_menu()
            
            # Create numbered, selectable line
            print(f"{BRIGHT_BLUE}{i:2d}.{RESET} {id_str} {size_str} {time_str}")
            print(f"     {ops_str}")
            
            # Add spacing between entries
            if i < len(all_objects):
                print()
        
        print(f"\n{BRIGHT_BLUE}{'─' * 60}{RESET}")
        print(f"{BRIGHT_GREEN}💡 Use expansion ID or line number for operations{RESET}")
        
    except S3Error as err:
        print(f"{BRIGHT_MAGENTA}❌ MinIO Error: {err}{RESET}", file=sys.stderr)
        sys.exit(1)

def main():
    """Main function"""
    try:
        client = connect_to_minio()
        
        # Test connection
        client.list_buckets()
        
        list_expansions_chronologically(client)
            
    except S3Error as err:
        print(f"MinIO Error: {err}", file=sys.stderr)
        sys.exit(1)
    except Exception as err:
        print(f"Error: {err}", file=sys.stderr)
        sys.exit(1)

if __name__ == "__main__":
    main()