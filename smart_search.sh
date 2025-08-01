#!/bin/bash

# DN Smart File Search Tool (Bash Version)
# Searches for files/folders across local system and Google Drive
# Created by DN
# Repository: https://github.com/DeepDN/DN_Smart_File_Search_Tool.git

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Global variables
SEARCH_TERMS=()
FILE_ONLY=false
FOLDER_ONLY=false
EXACT_MATCH=false
LOCAL_ONLY=false
DRIVE_ONLY=false
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Function to display DN banner
display_banner() {
    echo -e "${CYAN}"
    cat << 'EOF'
██████╗ ███╗   ██╗
██╔══██╗████╗  ██║
██║  ██║██╔██╗ ██║
██║  ██║██║╚██╗██║
██████╔╝██║ ╚████║
╚═════╝ ╚═╝  ╚═══╝

Smart File Search Tool
Created by DN
EOF
    echo -e "${NC}"
}

# Loading animation function
show_loading() {
    local message="$1"
    local pid=$2
    local chars="⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
    local i=0
    
    while kill -0 $pid 2>/dev/null; do
        printf "\r${chars:$i:1} $message..." 
        i=$(( (i+1) % ${#chars} ))
        sleep 0.1
    done
    printf "\r$(printf '%*s' $((${#message} + 10)) '')\r"
}

# Function to display usage
usage() {
    cat << EOF
Smart File Search Script

Usage: $0 [OPTIONS]

OPTIONS:
    -s, --search TERMS      Search term(s) - separate multiple with comma, semicolon, or pipe
    -f, --file-only         Search files only
    -d, --folder-only       Search folders only
    -e, --exact-match       Exact name match only
    -l, --local-only        Search local system only
    -g, --drive-only        Search Google Drive only
    -h, --help              Show this help message

Examples:
    $0                                           # Interactive mode
    $0 --search "config"                         # Search for 'config'
    $0 --search "config,backup,log"              # Multiple keywords
    $0 --search "*.pdf" --file-only              # Search PDF files only
    $0 --search "Documents" --folder-only --exact-match

Multiple Keywords:
    Use comma, semicolon, or pipe to separate multiple search terms:
    --search "config,backup,log"
    --search "config;backup;log"  
    --search "config|backup|log"

EOF
}

# Function to parse multiple search terms
parse_search_terms() {
    local input="$1"
    # Replace semicolons and pipes with commas, then split
    input=$(echo "$input" | sed 's/[;|]/,/g')
    IFS=',' read -ra SEARCH_TERMS <<< "$input"
    
    # Trim whitespace from each term
    for i in "${!SEARCH_TERMS[@]}"; do
        SEARCH_TERMS[i]=$(echo "${SEARCH_TERMS[i]}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    done
}

# Function to format file size
format_size() {
    local size=$1
    if [ "$size" -eq 0 ]; then
        echo "0 B"
    elif [ "$size" -lt 1024 ]; then
        echo "${size} B"
    elif [ "$size" -lt 1048576 ]; then
        echo "$(( size / 1024 )) KB"
    elif [ "$size" -lt 1073741824 ]; then
        echo "$(( size / 1048576 )) MB"
    else
        echo "$(( size / 1073741824 )) GB"
    fi
}

# Function to search local system
search_local_system() {
    local results_file="/tmp/local_search_results.txt"
    
    # Clear previous results
    > "$results_file"
    
    # Start background search
    {
        # Build find command for multiple terms
        for search_term in "${SEARCH_TERMS[@]}"; do
            local find_cmd="find / -type f -o -type d"
            
            # Add type filter
            if [ "$FILE_ONLY" = true ]; then
                find_cmd="find / -type f"
            elif [ "$FOLDER_ONLY" = true ]; then
                find_cmd="find / -type d"
            fi
            
            # Add name filter
            if [ "$EXACT_MATCH" = true ]; then
                find_cmd="$find_cmd -name \"$search_term\""
            else
                find_cmd="$find_cmd -iname \"*$search_term*\""
            fi
            
            # Add exclusions for system directories
            find_cmd="$find_cmd -not -path \"/proc/*\" -not -path \"/sys/*\" -not -path \"/dev/*\" -not -path \"/run/*\" -not -path \"/tmp/*\""
            
            # Execute search and handle errors
            eval "$find_cmd" 2>/dev/null | while IFS= read -r filepath; do
                if [ -e "$filepath" ]; then
                    local filename=$(basename "$filepath")
                    local filetype="file"
                    local filesize=0
                    local modified=""
                    
                    if [ -d "$filepath" ]; then
                        filetype="folder"
                        filesize=0
                    elif [ -f "$filepath" ]; then
                        filesize=$(stat -f%z "$filepath" 2>/dev/null || stat -c%s "$filepath" 2>/dev/null || echo "0")
                    fi
                    
                    # Get modification time
                    if command -v stat >/dev/null 2>&1; then
                        modified=$(stat -f%Sm "$filepath" 2>/dev/null || stat -c%y "$filepath" 2>/dev/null | cut -d'.' -f1 || echo "Unknown")
                    else
                        modified="Unknown"
                    fi
                    
                    echo "LOCAL|$filename|$filepath|$filetype|$filesize|$modified" >> "$results_file"
                fi
            done
        done
    } &
    
    local search_pid=$!
    show_loading "Searching local system" $search_pid
    wait $search_pid
    
    local count=$(wc -l < "$results_file" 2>/dev/null || echo "0")
    echo -e "${GREEN}Found $count local matches${NC}"
    
    echo "$results_file"
}

# Function to authenticate and search Google Drive
search_google_drive() {
    local results_file="/tmp/drive_search_results.txt"
    
    # Clear previous results
    > "$results_file"
    
    # Check if Python script exists and Google libraries are available
    if ! command -v python3 >/dev/null 2>&1; then
        echo -e "${YELLOW}WARNING: Python3 not found. Skipping Google Drive search.${NC}"
        echo "$results_file"
        return
    fi
    
    # Create a simple Python script for Google Drive search with multiple terms
    cat > "/tmp/drive_search.py" << 'EOF'
import sys
import os
import pickle
import json
from datetime import datetime

try:
    from googleapiclient.discovery import build
    from google_auth_oauthlib.flow import InstalledAppFlow
    from google.auth.transport.requests import Request
except ImportError:
    print("Google API libraries not available", file=sys.stderr)
    sys.exit(1)

def authenticate_google_drive():
    creds = None
    scopes = ['https://www.googleapis.com/auth/drive.readonly']
    token_file = 'token.pickle'
    credentials_file = 'credentials.json'
    
    if os.path.exists(token_file):
        with open(token_file, 'rb') as token:
            creds = pickle.load(token)
    
    if not creds or not creds.valid:
        if creds and creds.expired and creds.refresh_token:
            try:
                creds.refresh(Request())
            except:
                creds = None
        
        if not creds:
            if not os.path.exists(credentials_file):
                return None
            
            # Prompt for Gmail credentials (optional)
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
                flow = InstalledAppFlow.from_client_secrets_file(credentials_file, scopes)
                creds = flow.run_local_server(port=0)
            except:
                return None
        
        with open(token_file, 'wb') as token:
            pickle.dump(creds, token)
    
    try:
        return build('drive', 'v3', credentials=creds)
    except:
        return None

def search_drive(service, search_terms, file_only, folder_only, exact_match):
    all_files = []
    found_ids = set()
    
    for search_term in search_terms:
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
        
        try:
            response = service.files().list(
                q=query,
                fields="files(id,name,mimeType,size,modifiedTime,parents)",
                pageSize=1000
            ).execute()
            
            files = response.get('files', [])
            for file_info in files:
                if file_info['id'] not in found_ids:
                    all_files.append(file_info)
                    found_ids.add(file_info['id'])
        except:
            continue
    
    return all_files

if __name__ == "__main__":
    if len(sys.argv) < 5:
        sys.exit(1)
    
    search_terms = sys.argv[1].split(',')
    search_terms = [term.strip() for term in search_terms if term.strip()]
    file_only = sys.argv[2] == "true"
    folder_only = sys.argv[3] == "true"
    exact_match = sys.argv[4] == "true"
    
    service = authenticate_google_drive()
    if not service:
        sys.exit(1)
    
    files = search_drive(service, search_terms, file_only, folder_only, exact_match)
    
    for file_info in files:
        is_folder = file_info['mimeType'] == 'application/vnd.google-apps.folder'
        item_type = 'folder' if is_folder else 'file'
        size = int(file_info.get('size', 0)) if not is_folder else 0
        
        try:
            modified = datetime.fromisoformat(file_info.get('modifiedTime', '').replace('Z', '+00:00'))
            modified_str = modified.strftime("%Y-%m-%d %H:%M:%S")
        except:
            modified_str = "Unknown"
        
        # Simple path construction (just the filename for now)
        path = file_info['name']
        
        print(f"DRIVE|{file_info['name']}|{path}|{item_type}|{size}|{modified_str}")
EOF
    
    # Convert search terms array to comma-separated string
    local search_terms_str=$(IFS=','; echo "${SEARCH_TERMS[*]}")
    
    # Run Python script for Google Drive search in background
    {
        python3 "/tmp/drive_search.py" "$search_terms_str" "$FILE_ONLY" "$FOLDER_ONLY" "$EXACT_MATCH" >> "$results_file" 2>/dev/null
    } &
    
    local search_pid=$!
    show_loading "Searching Google Drive" $search_pid
    wait $search_pid
    
    local count=$(wc -l < "$results_file" 2>/dev/null || echo "0")
    if [ "$count" -gt 0 ]; then
        echo -e "${GREEN}Found $count Google Drive matches${NC}"
    else
        echo -e "${YELLOW}Google Drive search failed or no matches found.${NC}"
    fi
    
    # Clean up
    rm -f "/tmp/drive_search.py"
    
    echo "$results_file"
}

# Function to display results
display_results() {
    local local_results="$1"
    local drive_results="$2"
    local total_count=0
    
    # Count total results
    if [ -f "$local_results" ]; then
        total_count=$((total_count + $(wc -l < "$local_results")))
    fi
    if [ -f "$drive_results" ]; then
        total_count=$((total_count + $(wc -l < "$drive_results")))
    fi
    
    if [ "$total_count" -eq 0 ]; then
        echo -e "\n${RED}No matches found for: $(IFS=', '; echo "${SEARCH_TERMS[*]}")${NC}"
        return
    fi
    
    echo -e "\n${GREEN}Found $total_count match(es) for: $(IFS=', '; echo "${SEARCH_TERMS[*]}")${NC}\n"
    
    # Display local results
    if [ -f "$local_results" ] && [ -s "$local_results" ]; then
        echo -e "${BLUE}LOCAL SYSTEM:${NC}"
        echo "$(printf '%*s' 50 | tr ' ' '-')"
        
        while IFS='|' read -r location name path type size modified; do
            if [ "$type" = "folder" ]; then
                icon="[FOLDER]"
                size_str="N/A"
            else
                icon="[FILE]"
                size_str=$(format_size "$size")
            fi
            
            echo -e "${icon} ${name}"
            echo "   Path: ${path}"
            echo "   Size: ${size_str}"
            echo "   Modified: ${modified}"
            echo
        done < "$local_results"
    fi
    
    # Display Google Drive results
    if [ -f "$drive_results" ] && [ -s "$drive_results" ]; then
        echo -e "${CYAN}GOOGLE DRIVE:${NC}"
        echo "$(printf '%*s' 50 | tr ' ' '-')"
        
        while IFS='|' read -r location name path type size modified; do
            if [ "$type" = "folder" ]; then
                icon="[FOLDER]"
                size_str="N/A"
            else
                icon="[FILE]"
                size_str=$(format_size "$size")
            fi
            
            echo -e "${icon} ${name}"
            echo "   Path: /${path}"
            echo "   Size: ${size_str}"
            echo "   Modified: ${modified}"
            echo
        done < "$drive_results"
    fi
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -s|--search)
            parse_search_terms "$2"
            shift 2
            ;;
        -f|--file-only)
            FILE_ONLY=true
            shift
            ;;
        -d|--folder-only)
            FOLDER_ONLY=true
            shift
            ;;
        -e|--exact-match)
            EXACT_MATCH=true
            shift
            ;;
        -l|--local-only)
            LOCAL_ONLY=true
            shift
            ;;
        -g|--drive-only)
            DRIVE_ONLY=true
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
done

# Display banner
display_banner

# Validate conflicting arguments
if [ "$FILE_ONLY" = true ] && [ "$FOLDER_ONLY" = true ]; then
    echo -e "${RED}Error: Cannot use --file-only and --folder-only together${NC}"
    exit 1
fi

if [ "$LOCAL_ONLY" = true ] && [ "$DRIVE_ONLY" = true ]; then
    echo -e "${RED}Error: Cannot use --local-only and --drive-only together${NC}"
    exit 1
fi

# Get search terms if not provided
if [ ${#SEARCH_TERMS[@]} -eq 0 ]; then
    echo -e "${YELLOW}You can search for multiple keywords by separating them with comma, semicolon, or pipe${NC}"
    echo -e "${YELLOW}   Example: config,backup,log or config;backup;log or config|backup|log${NC}\n"
    echo -n "Enter file or folder name(s) to search: "
    read -r search_input
    if [ -z "$search_input" ]; then
        echo -e "${RED}No search term provided. Exiting.${NC}"
        exit 1
    fi
    parse_search_terms "$search_input"
fi

if [ ${#SEARCH_TERMS[@]} -eq 0 ]; then
    echo -e "${RED}No valid search terms found. Exiting.${NC}"
    exit 1
fi

echo -e "\n${GREEN}Searching for: $(IFS=', '; echo "${SEARCH_TERMS[*]}")${NC}"
echo "$(printf '%*s' 60 | tr ' ' '=')"

# Perform searches
local_results_file=""
drive_results_file=""

if [ "$DRIVE_ONLY" != true ]; then
    local_results_file=$(search_local_system)
fi

if [ "$LOCAL_ONLY" != true ]; then
    drive_results_file=$(search_google_drive)
fi

# Display results
display_results "$local_results_file" "$drive_results_file"

# Show completion message
echo ""
echo "$(printf '%*s' 60 | tr ' ' '=')"
echo -e "${MAGENTA}Search completed! Created by DN${NC}"
echo "$(printf '%*s' 60 | tr ' ' '=')"

# Clean up temporary files
[ -n "$local_results_file" ] && rm -f "$local_results_file"
[ -n "$drive_results_file" ] && rm -f "$drive_results_file"
