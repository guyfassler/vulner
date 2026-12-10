# Vulner

Automated network discovery, enumeration, and vulnerability reporting tool written in Bash.

## Features

- Host discovery using Nmap
- TCP and UDP port scanning
- Service and version detection
- Weak credential assessment with Hydra
- NSE discovery and vulnerability scripts
- Searchsploit integration
- Consolidated reporting and evidence archiving

## Requirements

- Linux
- Nmap
- Masscan
- Hydra
- Searchsploit

The script checks for required tools and attempts to install missing dependencies.

## Usage

```bash
sudo ./vulner.sh
```

The tool will prompt for:

- Target network
- Output directory
- Scan mode (Basic or Full)
- Credential lists (default or custom)

## Scan Modes

### Basic
- Host discovery
- TCP/UDP scanning
- Service detection
- Credential checks

### Full
Includes everything in Basic mode plus:

- NSE discovery scripts
- Vulnerability scanning
- Searchsploit analysis

## Output

Generated results include:

- Port scan results
- Service enumeration
- Weak credential findings
- Vulnerability reports
- Searchable log file
- Optional ZIP archive

## Disclaimer

This tool is intended for educational purposes and authorised security testing only.

## Author

Guy Fassler
