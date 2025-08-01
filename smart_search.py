#!/usr/bin/env python3
"""
DN Smart File Search Tool
Searches for files/folders across local system and Google Drive
Created by DN
Repository: https://github.com/DeepDN/DN_Smart_File_Search_Tool.git
"""

import os
import sys
import argparse
import subprocess
from pathlib import Path
from datetime import datetime
import json
import pickle
import time
import threading
from typing import List, Dict, Optional, Tuple

try:
    from googleapiclient.discovery import build
    from google_auth_oauthlib.flow import InstalledAppFlow
    from google.auth.transport.requests import Request
    GOOGLE_AVAILABLE = True
except ImportError:
    GOOGLE_AVAILABLE = False
    print("Warning: Google API libraries not installed. Google Drive search will be disabled.")
    print("Install with: pip install google-api-python-client google-auth-httplib2 google-auth-oauthlib")

class LoadingAnimation:
    def __init__(self, message="Searching"):
        self.message = message
        self.running = False
        self.thread = None
        
    def _animate(self):
        chars = "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
        idx = 0
        while self.running:
            print(f"\r{chars[idx % len(chars)]} {self.message}...", end="", flush=True)
            idx += 1
            time.sleep(0.1)
    
    def start(self):
        self.running = True
        self.thread = threading.Thread(target=self._animate)
        self.thread.daemon = True
        self.thread.start()
    
    def stop(self):
        self.running = False
        if self.thread:
            self.thread.join()
        print("\r" + " " * (len(self.message) + 10) + "\r", end="", flush=True)

def display_banner():
    """Display DN banner in big ASCII art"""
    banner = """
██████╗ ███╗   ██╗
██╔══██╗████╗  ██║
██║  ██║██╔██╗ ██║
██║  ██║██║╚██╗██║
██████╔╝██║ ╚████║
╚═════╝ ╚═╝  ╚═══╝

Smart File Search Tool
Created by DN
"""
    print("\033[96m" + banner + "\033[0m")  # Cyan color

class SmartSearch:
    def __init__(self):
        self.google_service = None
        self.scopes = ['https://www.googleapis.com/auth/drive.readonly']
        self.loading_animation = None
        
    def authenticate_google_drive(self) -> bool:
        """Authenticate with Google Drive API"""
        if not GOOGLE_AVAILABLE:
            return False
            
        creds = None
        token_file = 'token.pickle'
        credentials_file = 'credentials.json'
        
        # Check if token file exists
        if os.path.exists(token_file):
            with open(token_file, 'rb') as token:
                creds = pickle.load(token)
        
        # If there are no valid credentials, get them
        if not creds or not creds.valid:
            if creds and creds.expired and creds.refresh_token:
                try:
                    creds.refresh(Request())
                except Exception as e:
                    print(f"Error refreshing credentials: {e}")
                    creds = None
            
            if not creds:
                if not os.path.exists(credentials_file):
                    print(f"\nGoogle Drive credentials file '{credentials_file}' not found!")
                    print("Please download it from Google Cloud Console and place it in the script directory.")
                    return False
                
                # Prompt for Gmail account credentials (optional)
                print("\nGoogle Drive Authentication Required")
                print("=" * 40)
                gmail_account = input("Enter your Gmail account ID (optional, press Enter to skip): ").strip()
                
                if gmail_account:
                    import getpass
                    gmail_password = getpass.getpass("Enter your Gmail password (optional): ")
                    print(f"Note: Using account {gmail_account} for Google Drive access")
                    print("The browser will open for OAuth authentication...")
                else:
                    print("Proceeding with standard OAuth authentication...")
                
                try:
                    flow = InstalledAppFlow.from_client_secrets_file(credentials_file, self.scopes)
                    creds = flow.run_local_server(port=0)
                except Exception as e:
                    print(f"Error during authentication: {e}")
                    return False
            
            # Save credentials for next run
            with open(token_file, 'wb') as token:
                pickle.dump(creds, token)
        
        try:
            self.google_service = build('drive', 'v3', credentials=creds)
            return True
        except Exception as e:
            print(f"Error building Google Drive service: {e}")
            return False

    def search_local_system(self, search_terms: List[str], file_only: bool = False, 
                          folder_only: bool = False, exact_match: bool = False) -> List[Dict]:
        """Search local system for files/folders with multiple keywords"""
        results = []
        
        # Start loading animation
        self.loading_animation = LoadingAnimation("Searching local system")
        self.loading_animation.start()
        
        print(f"Searching local system for: '{', '.join(search_terms)}'...")
        
        try:
            # Get all mount points to search across partitions
            mount_points = self._get_mount_points()
            
            for mount_point in mount_points:
                try:
                    for root, dirs, files in os.walk(mount_point):
                        # Skip system directories that might cause permission issues
                        if any(skip in root for skip in ['/proc', '/sys', '/dev', '/run', '/tmp']):
                            continue
                        
                        items_to_check = []
                        if not file_only:
                            items_to_check.extend([(d, 'folder') for d in dirs])
                        if not folder_only:
                            items_to_check.extend([(f, 'file') for f in files])
                        
                        for item_name, item_type in items_to_check:
                            match_found = self._check_multiple_keywords(item_name, search_terms, exact_match)
                            
                            if match_found:
                                full_path = os.path.join(root, item_name)
                                try:
                                    stat_info = os.stat(full_path)
                                    size = stat_info.st_size if item_type == 'file' else 0
                                    modified = datetime.fromtimestamp(stat_info.st_mtime)
                                    
                                    results.append({
                                        'name': item_name,
                                        'path': full_path,
                                        'type': item_type,
                                        'size': size,
                                        'modified': modified,
                                        'location': 'local'
                                    })
                                except (OSError, PermissionError):
                                    # Skip files we can't access
                                    continue
                                    
                except (OSError, PermissionError):
                    # Skip directories we can't access
                    continue
        finally:
            # Stop loading animation
            if self.loading_animation:
                self.loading_animation.stop()
        
        print(f"Found {len(results)} local matches")
        return results

    def _check_multiple_keywords(self, item_name: str, search_terms: List[str], exact_match: bool) -> bool:
        """Check if item matches any of the search terms"""
        item_name_lower = item_name.lower()
        
        for term in search_terms:
            if exact_match:
                if item_name == term:
                    return True
            else:
                if term.lower() in item_name_lower:
                    return True
        return False

    def _get_mount_points(self) -> List[str]:
        """Get all mount points to search across partitions"""
        mount_points = ['/']  # Always include root
        
        try:
            # Try to get mount points from /proc/mounts
            with open('/proc/mounts', 'r') as f:
                for line in f:
                    parts = line.split()
                    if len(parts) >= 2:
                        mount_point = parts[1]
                        # Skip virtual filesystems
                        if not any(skip in mount_point for skip in 
                                 ['/proc', '/sys', '/dev', '/run', '/tmp', '/snap']):
                            if mount_point not in mount_points:
                                mount_points.append(mount_point)
        except:
            pass
        
        return mount_points

    def search_google_drive(self, search_terms: List[str], file_only: bool = False,
                          folder_only: bool = False, exact_match: bool = False) -> List[Dict]:
        """Search Google Drive for files/folders with multiple keywords"""
        if not self.google_service:
            return []
        
        results = []
        
        # Start loading animation
        self.loading_animation = LoadingAnimation("Searching Google Drive")
        self.loading_animation.start()
        
        print(f"Searching Google Drive for: '{', '.join(search_terms)}'...")
        
        try:
            for search_term in search_terms:
                try:
                    # Build query
                    query_parts = []
                    if file_only:
                        query_parts.append("mimeType != 'application/vnd.google-apps.folder'")
                    elif folder_only:
                        query_parts.append("mimeType = 'application/vnd.google-apps.folder'")
                    
                    query_parts.append("trashed = false")
                    
                    if exact_match:
                        query_parts.append(f"name = '{search_term}'")
                    else:
                        query_parts.append(f"name contains '{search_term}'")
                    
                    query = " and ".join(query_parts)
                    
                    # Execute search
                    response = self.google_service.files().list(
                        q=query,
                        fields="files(id,name,mimeType,size,modifiedTime,parents)",
                        pageSize=1000
                    ).execute()
                    
                    files = response.get('files', [])
                    
                    for file_info in files:
                        # Check if already added (avoid duplicates from multiple search terms)
                        if any(r['id'] == file_info['id'] for r in results if 'id' in r):
                            continue
                        
                        # Get full path
                        full_path = self._get_google_drive_path(file_info)
                        
                        # Determine type
                        is_folder = file_info['mimeType'] == 'application/vnd.google-apps.folder'
                        item_type = 'folder' if is_folder else 'file'
                        
                        # Get size (folders don't have size in Drive API)
                        size = int(file_info.get('size', 0)) if not is_folder else 0
                        
                        # Parse modified time
                        modified_str = file_info.get('modifiedTime', '')
                        try:
                            modified = datetime.fromisoformat(modified_str.replace('Z', '+00:00'))
                        except:
                            modified = datetime.now()
                        
                        results.append({
                            'name': file_info['name'],
                            'path': full_path,
                            'type': item_type,
                            'size': size,
                            'modified': modified,
                            'location': 'google_drive',
                            'id': file_info['id']
                        })
                        
                except Exception as e:
                    print(f"Error searching Google Drive for '{search_term}': {e}")
                    continue
        finally:
            # Stop loading animation
            if self.loading_animation:
                self.loading_animation.stop()
        
        print(f"Found {len(results)} Google Drive matches")
        return results

    def _get_google_drive_path(self, file_info: Dict) -> str:
        """Get full path for Google Drive file"""
        try:
            path_parts = [file_info['name']]
            parents = file_info.get('parents', [])
            
            # Build path by traversing parents
            current_parents = parents
            while current_parents:
                parent_id = current_parents[0]
                if parent_id == 'root':
                    break
                
                try:
                    parent_info = self.google_service.files().get(
                        fileId=parent_id,
                        fields="name,parents"
                    ).execute()
                    
                    path_parts.insert(0, parent_info['name'])
                    current_parents = parent_info.get('parents', [])
                except:
                    break
            
            return '/'.join(path_parts)
        except:
            return file_info['name']

    def format_size(self, size_bytes: int) -> str:
        """Format file size in human readable format"""
        if size_bytes == 0:
            return "0 B"
        
        for unit in ['B', 'KB', 'MB', 'GB', 'TB']:
            if size_bytes < 1024.0:
                return f"{size_bytes:.1f} {unit}"
            size_bytes /= 1024.0
        return f"{size_bytes:.1f} PB"

    def display_results(self, results: List[Dict], search_terms: List[str]):
        """Display search results in a clean format"""
        if not results:
            print(f"\nNo matches found for: {', '.join(search_terms)}")
            return
        
        print(f"\nFound {len(results)} match(es) for: {', '.join(search_terms)}\n")
        
        # Group by location
        local_results = [r for r in results if r['location'] == 'local']
        drive_results = [r for r in results if r['location'] == 'google_drive']
        
        if local_results:
            print("LOCAL SYSTEM:")
            print("-" * 50)
            for result in local_results:
                icon = "[FOLDER]" if result['type'] == 'folder' else "[FILE]"
                size_str = self.format_size(result['size']) if result['type'] == 'file' else "N/A"
                modified_str = result['modified'].strftime("%Y-%m-%d %H:%M:%S")
                
                print(f"{icon} {result['name']}")
                print(f"   Path: {result['path']}")
                print(f"   Size: {size_str}")
                print(f"   Modified: {modified_str}")
                print()
        
        if drive_results:
            print("GOOGLE DRIVE:")
            print("-" * 50)
            for result in drive_results:
                icon = "[FOLDER]" if result['type'] == 'folder' else "[FILE]"
                size_str = self.format_size(result['size']) if result['type'] == 'file' else "N/A"
                modified_str = result['modified'].strftime("%Y-%m-%d %H:%M:%S")
                
                print(f"{icon} {result['name']}")
                print(f"   Path: /{result['path']}")
                print(f"   Size: {size_str}")
                print(f"   Modified: {modified_str}")
                print()

def parse_search_terms(search_input: str) -> List[str]:
    """Parse search input into multiple terms"""
    # Split by comma, semicolon, or pipe, and clean up
    import re
    terms = re.split(r'[,;|]', search_input)
    return [term.strip() for term in terms if term.strip()]

def main():
    # Display banner first
    display_banner()
    
    parser = argparse.ArgumentParser(
        description="Smart file search across local system and Google Drive",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  python smart_search.py                           # Interactive mode
  python smart_search.py --search "config"         # Search for 'config'
  python smart_search.py --search "config,backup"  # Multiple keywords
  python smart_search.py --search "*.pdf" --file-only
  python smart_search.py --search "Documents" --folder-only --exact-match

Multiple Keywords:
  Use comma, semicolon, or pipe to separate multiple search terms:
  --search "config,backup,log"
  --search "config;backup;log"  
  --search "config|backup|log"
        """
    )
    
    parser.add_argument('--search', '-s', help='Search term(s) - separate multiple terms with comma, semicolon, or pipe')
    parser.add_argument('--file-only', '-f', action='store_true', help='Search files only')
    parser.add_argument('--folder-only', '-d', action='store_true', help='Search folders only')
    parser.add_argument('--exact-match', '-e', action='store_true', help='Exact name match only')
    parser.add_argument('--local-only', '-l', action='store_true', help='Search local system only')
    parser.add_argument('--drive-only', '-g', action='store_true', help='Search Google Drive only')
    
    args = parser.parse_args()
    
    # Validate conflicting arguments
    if args.file_only and args.folder_only:
        print("Error: Cannot use --file-only and --folder-only together")
        sys.exit(1)
    
    if args.local_only and args.drive_only:
        print("Error: Cannot use --local-only and --drive-only together")
        sys.exit(1)
    
    # Get search terms
    search_input = args.search
    if not search_input:
        print("You can search for multiple keywords by separating them with comma, semicolon, or pipe")
        print("   Example: config,backup,log or config;backup;log or config|backup|log\n")
        search_input = input("Enter file or folder name(s) to search: ").strip()
        if not search_input:
            print("No search term provided. Exiting.")
            sys.exit(1)
    
    # Parse multiple search terms
    search_terms = parse_search_terms(search_input)
    if not search_terms:
        print("No valid search terms found. Exiting.")
        sys.exit(1)
    
    print(f"\nSearching for: {', '.join(search_terms)}")
    print("=" * 60)
    
    # Initialize search
    searcher = SmartSearch()
    all_results = []
    
    # Search local system
    if not args.drive_only:
        local_results = searcher.search_local_system(
            search_terms, args.file_only, args.folder_only, args.exact_match
        )
        all_results.extend(local_results)
    
    # Search Google Drive
    if not args.local_only and GOOGLE_AVAILABLE:
        if searcher.authenticate_google_drive():
            drive_results = searcher.search_google_drive(
                search_terms, args.file_only, args.folder_only, args.exact_match
            )
            all_results.extend(drive_results)
        else:
            print("Google Drive search failed. Continuing with local search only.")
    
    # Display results
    searcher.display_results(all_results, search_terms)
    
    # Show completion message
    print("\n" + "=" * 60)
    print("Search completed! Created by DN")
    print("=" * 60)

if __name__ == "__main__":
    main()
