# DN Smart File Search Tool

A comprehensive command-line tool that searches for files and folders across your local system and Google Drive with a single command.

**Created by DN**

## Repository

GitHub: https://github.com/DeepDN/DN_Smart_File_Search_Tool.git

## Features

- **Unified Search**: Search both local system and Google Drive simultaneously
- **Fast Local Search**: Searches across all partitions and mount points
- **Google Drive Integration**: Full Google Drive search with authentication
- **Rich Information**: Shows file size, modification date, and full paths
- **Flexible Filtering**: File-only, folder-only, and exact-match options
- **Clean Output**: Color-coded, organized results with loading animations
- **Multiple Versions**: Both Python and Bash implementations
- **Multiple Keywords**: Search for multiple terms simultaneously
- **Loading Animation**: Beautiful spinning loader during search
- **DN Banner**: Personalized ASCII art banner
- **Gmail Authentication**: Optional Gmail account prompts for Google Drive access

## Quick Start

1. **Run the setup script:**
   ```bash
   chmod +x setup.sh
   ./setup.sh
   ```

2. **Set up Google Drive credentials:**
   - Go to [Google Cloud Console](https://console.cloud.google.com/)
   - Create/select a project
   - Enable Google Drive API
   - Create OAuth 2.0 credentials
   - Download as `credentials.json` and place in script directory

3. **Start searching:**
   ```bash
   ./smart_search.py
   # or
   ./smart_search.sh
   ```

## Google Drive Authentication

When you first run the script and search Google Drive, you'll be prompted for:

1. **Gmail Account ID** (optional): Enter your Gmail address or press Enter to skip
2. **Gmail Password** (optional): Enter your password or press Enter to skip

**Note**: These prompts are optional. The script will proceed with standard OAuth authentication regardless of whether you provide Gmail credentials. The OAuth flow will open a browser window for secure authentication.

## Usage Examples

### Interactive Mode
```bash
./smart_search.py
# Shows DN banner and prompts for search term(s)
```

### Multiple Keywords Search
```bash
# Search for multiple terms (comma-separated)
./smart_search.py --search "config,backup,log"

# Using semicolons
./smart_search.py --search "config;backup;log"

# Using pipes
./smart_search.py --search "config|backup|log"
```

### Single Keyword Search
```bash
# Basic search
./smart_search.py --search "config"

# Search files only
./smart_search.py --search "*.pdf" --file-only

# Search folders only with exact match
./smart_search.py --search "Documents" --folder-only --exact-match

# Local system only
./smart_search.py --search "backup" --local-only

# Google Drive only
./smart_search.py --search "presentation" --drive-only
```

## Command Line Options

| Option | Short | Description |
|--------|-------|-------------|
| `--search TERMS` | `-s` | Search term(s) - separate multiple with comma, semicolon, or pipe |
| `--file-only` | `-f` | Search files only |
| `--folder-only` | `-d` | Search folders only |
| `--exact-match` | `-e` | Exact name match only |
| `--local-only` | `-l` | Search local system only |
| `--drive-only` | `-g` | Search Google Drive only |
| `--help` | `-h` | Show help message |

## Sample Output

```
██████╗ ███╗   ██╗
██╔══██╗████╗  ██║
██║  ██║██╔██╗ ██║
██║  ██║██║╚██╗██║
██████╔╝██║ ╚████║
╚═════╝ ╚═╝  ╚═══╝

Smart File Search Tool
Created by DN

Searching for: config, backup
============================================================

Google Drive Authentication Required
========================================
Enter your Gmail account ID (optional, press Enter to skip): user@gmail.com
Enter your Gmail password (optional): 
Note: Using account user@gmail.com for Google Drive access
The browser will open for OAuth authentication...

Searching local system for: 'config, backup'...
Searching Google Drive for: 'config, backup'...

Found 3 local matches
Found 2 Google Drive matches

Found 5 match(es) for: config, backup

LOCAL SYSTEM:
--------------------------------------------------
[FILE] config.json
   Path: /home/user/.app/config.json
   Size: 2.3 KB
   Modified: 2024-01-15 14:30:22

[FOLDER] backup
   Path: /home/user/backup
   Size: N/A
   Modified: 2024-01-10 09:15:33

GOOGLE DRIVE:
--------------------------------------------------
[FILE] app_config.txt
   Path: /Projects/MyApp/app_config.txt
   Size: 1.5 KB
   Modified: 2024-01-12 16:45:10

============================================================
Search completed! Created by DN
============================================================
```

## Requirements

### Python Version (Recommended)
- Python 3.6+
- Google API Python libraries:
  ```bash
  pip install google-api-python-client google-auth-httplib2 google-auth-oauthlib
  ```

### Bash Version
- Bash 4.0+
- Python 3.6+ (for Google Drive functionality)
- Standard Unix utilities (find, stat, etc.)

## Google Drive Setup

1. **Create Google Cloud Project:**
   - Visit [Google Cloud Console](https://console.cloud.google.com/)
   - Create a new project or select existing one

2. **Enable Google Drive API:**
   - Go to "APIs & Services" > "Library"
   - Search for "Google Drive API"
   - Click "Enable"

3. **Create Credentials:**
   - Go to "APIs & Services" > "Credentials"
   - Click "Create Credentials" > "OAuth 2.0 Client ID"
   - Choose "Desktop Application"
   - Download the JSON file

4. **Setup Credentials:**
   - Rename the downloaded file to `credentials.json`
   - Place it in the same directory as the script

5. **First Run Authentication:**
   - The script will prompt for Gmail credentials (optional)
   - A browser will open for OAuth authentication
   - Grant necessary permissions
   - Credentials will be saved for future use

## File Structure

```
DN_Smart_File_Search_Tool/
├── smart_search.py      # Main Python script (recommended)
├── smart_search.sh      # Bash version
├── setup.sh            # Setup script
├── README.md           # This file
├── credentials.json    # Google Drive credentials (you provide)
└── token.pickle        # Auto-generated auth token
```

## Security Notes

- `credentials.json` contains sensitive information - keep it secure
- `token.pickle` is auto-generated and contains access tokens
- Both files should not be shared or committed to version control
- The script only requests read-only access to Google Drive
- Gmail credentials prompted are optional and not stored

## Troubleshooting

### Google Drive Authentication Issues
- Ensure `credentials.json` is in the correct location
- Check that Google Drive API is enabled in your project
- Verify OAuth consent screen is configured
- Delete `token.pickle` and re-authenticate if needed
- Gmail credential prompts are optional - you can skip them

### Local Search Issues
- Script requires appropriate permissions to search system directories
- Some directories may be skipped due to permission restrictions
- Use `sudo` if you need to search restricted areas (not recommended)

### Performance Tips
- Use specific search terms to reduce search time
- Use `--file-only` or `--folder-only` to narrow results
- Use `--local-only` or `--drive-only` for faster targeted searches

## Use Cases

- **System Administrators**: Quickly locate configuration files across systems
- **DevOps Engineers**: Find deployment scripts and configs in local and cloud storage
- **IT Auditors**: Comprehensive file location tracking
- **Developers**: Locate project files across different storage locations
- **General Users**: Find lost files across all storage locations

## Contributing

Feel free to submit issues, feature requests, or pull requests to improve the script.

## License

This script is provided as-is for educational and practical use. Modify as needed for your requirements.

## Requirements

### Python Version (Recommended)
- Python 3.6+
- Google API Python libraries:
  ```bash
  pip install google-api-python-client google-auth-httplib2 google-auth-oauthlib
  ```

### Bash Version
- Bash 4.0+
- Python 3.6+ (for Google Drive functionality)
- Standard Unix utilities (find, stat, etc.)

## Google Drive Setup

1. **Create Google Cloud Project:**
   - Visit [Google Cloud Console](https://console.cloud.google.com/)
   - Create a new project or select existing one

2. **Enable Google Drive API:**
   - Go to "APIs & Services" > "Library"
   - Search for "Google Drive API"
   - Click "Enable"

3. **Create Credentials:**
   - Go to "APIs & Services" > "Credentials"
   - Click "Create Credentials" > "OAuth 2.0 Client ID"
   - Choose "Desktop Application"
   - Download the JSON file

4. **Setup Credentials:**
   - Rename the downloaded file to `credentials.json`
   - Place it in the same directory as the script

5. **First Run Authentication:**
   - The script will open a browser for authentication
   - Grant necessary permissions
   - Credentials will be saved for future use

## File Structure

```
DN_Smart_File_Search_Tool/
├── smart_search.py      # Main Python script (recommended)
├── smart_search.sh      # Bash version
├── setup.sh            # Setup script
├── README.md           # This file
├── credentials.json    # Google Drive credentials (you provide)
└── token.pickle        # Auto-generated auth token
```

## Security Notes

- `credentials.json` contains sensitive information - keep it secure
- `token.pickle` is auto-generated and contains access tokens
- Both files should not be shared or committed to version control
- The script only requests read-only access to Google Drive

## Troubleshooting

### Google Drive Authentication Issues
- Ensure `credentials.json` is in the correct location
- Check that Google Drive API is enabled in your project
- Verify OAuth consent screen is configured
- Delete `token.pickle` and re-authenticate if needed

### Local Search Issues
- Script requires appropriate permissions to search system directories
- Some directories may be skipped due to permission restrictions
- Use `sudo` if you need to search restricted areas (not recommended)

### Performance Tips
- Use specific search terms to reduce search time
- Use `--file-only` or `--folder-only` to narrow results
- Use `--local-only` or `--drive-only` for faster targeted searches

## Use Cases

- **System Administrators**: Quickly locate configuration files across systems
- **DevOps Engineers**: Find deployment scripts and configs in local and cloud storage
- **IT Auditors**: Comprehensive file location tracking
- **Developers**: Locate project files across different storage locations
- **General Users**: Find lost files across all storage locations

## Contributing

Feel free to submit issues, feature requests, or pull requests to improve the script.

## License

This script is provided as-is for educational and practical use. Modify as needed for your requirements.
