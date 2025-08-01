#!/bin/bash

# Setup script for DN Smart File Search Tool
# Repository: https://github.com/DeepDN/DN_Smart_File_Search_Tool.git

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}DN Smart File Search Tool - Setup Script${NC}\n"

# Check if Python 3 is installed
if ! command -v python3 &> /dev/null; then
    echo -e "${RED}Python 3 is not installed. Please install Python 3 first.${NC}"
    exit 1
fi

echo -e "${GREEN}Python 3 found${NC}"

# Install required Python packages
echo -e "${YELLOW}Installing required Python packages...${NC}"

pip3 install --user google-api-python-client google-auth-httplib2 google-auth-oauthlib

if [ $? -eq 0 ]; then
    echo -e "${GREEN}Python packages installed successfully${NC}"
else
    echo -e "${RED}Failed to install Python packages${NC}"
    exit 1
fi

# Make scripts executable
chmod +x smart_search.py
chmod +x smart_search.sh

echo -e "${GREEN}Scripts made executable${NC}"

# Create symlinks for easy access (optional)
echo -e "${YELLOW}Creating symlinks in /usr/local/bin (requires sudo)...${NC}"

if sudo ln -sf "$(pwd)/smart_search.py" /usr/local/bin/smart-search 2>/dev/null; then
    echo -e "${GREEN}Created symlink: smart-search -> smart_search.py${NC}"
else
    echo -e "${YELLOW}Could not create symlink (no sudo access). You can run the script directly.${NC}"
fi

echo -e "\n${GREEN}Setup completed!${NC}\n"

echo -e "${YELLOW}Next steps:${NC}"
echo "1. Set up Google Drive API credentials:"
echo "   - Go to https://console.cloud.google.com/"
echo "   - Create a new project or select existing one"
echo "   - Enable Google Drive API"
echo "   - Create credentials (OAuth 2.0 Client ID)"
echo "   - Download the credentials file as 'credentials.json'"
echo "   - Place it in this directory: $(pwd)"
echo ""
echo "2. Run the script:"
echo "   ./smart_search.py  (Python version - recommended)"
echo "   ./smart_search.sh  (Bash version)"
echo "   smart-search       (if symlink was created)"
echo ""
echo -e "${GREEN}Happy searching!${NC}"
