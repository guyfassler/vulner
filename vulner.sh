#!/bin/bash

echo "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
figlet "   Vulner"
echo "            ** Detection, Enumeration, Reporting **"
echo
echo "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo

# Check the current user; exit if not ‘root’. 
if [[ $(whoami) != "root" ]] ; then
	echo "This script requires $(tput bold setaf 1)root$(tput sgr0) privileges, please make sure that you run it as the$(tput bold setaf 1) root user." ; tput sgr0
	exit
fi

# Function to check tools exist on the system
function TOOL_CHK() {
	TOOLS="nmap hydra masscan searchsploit"
	for i in $TOOLS ; do

		if ! command -v "$i" >/dev/null 2>&1 ; then
			echo "[*] Installing $i..."
			if ! sudo apt-get install -y $i ; then
				tput setaf 1 ; echo "[!] Failed to install $i. Exiting." ; tput sgr0
				exit 1
			fi
			echo "[+] $i installed successfully."
		fi
	done
}

TOOL_CHK
echo

#1. Getting the User Input 
 #1.1 Get from the user a network to scan. 

 function IPVALIDATION() {
	while true; do

			read -p "[-] Please enter a network to scan.
>> " NETWORK
		echo
		echo "[*] Validating network..."
		echo
			if nmap -sL "$NETWORK" 2>/dev/null | grep -q "Nmap scan report for"; then
				tput setaf 5
				echo "[+] Network is valid."
				tput sgr0
				return 0
			fi

			tput setaf 1 ; echo "[!] Invalid input." ; tput sgr0

	done
}

IPVALIDATION
echo

#1.2 Get from the user a name for the output directory. 

# Storing the starting directory in variable   
START_DIR="$(pwd)"
 
read -p "[-] Please enter a directory for the output (if it doesn't already exist, we'll make it for you)
>>  " DIRC

DIRC="$(realpath -m "$DIRC")"

mkdir -p "$DIRC" || {
    echo "[!] Failed to create output directory."
    exit 1
}

cd "$DIRC" || exit 1


 #1.3 Allow the user to choose 'Basic' or 'Full'.
echo
tput bold ; read -p "[-] Please select mode: $(tput sgr0)

1) Basic scan

2) Full scan

>>  " MODE
echo

# A parameter 'FULL' is set to 0 and will be changed to 1 if a full scan is chosen.
FULL=0

# Function that scans for active hosts on the network to make further scanning more efficient (excluding the scanning device's IP)
function HD() {
echo "[+] Finding active hosts on the network..."
MYIP=$(hostname -I | awk '{print$1}')
nmap "$NETWORK" -sn -T5 | grep "Nmap scan report for" | sed -E 's/^Nmap scan report for //' | sed -E 's/.*\(([0-9.]+)\)/\1/'| grep -vx "$MYIP" > up_hosts.lst
echo
}

# SCAN and ADVSCAN functions. The $line variable refers to each line in up_hosts.lst as read by while loops below
function SCAN() {
		#tcp scan
	tput setaf 2 ; echo "[::] Scanning TCP ports on $line ..." ; tput sgr0
	nmap "$line" -p- -sV -T5 -oA "$line"_tcp
	echo
	
	# udp scan
	tput setaf 2 ; echo "[::] Scanning UDP ports on $line..." ; tput sgr0
	sudo masscan "$line" -pU:1-65535 --rate=10000 -oL "${line}_udp.lst"
	echo

	# nmap brute
	tput setaf 2 ; echo "[::] Attempting to find weak credentials for $line" ; tput sgr0
	nmap "$line" -sV --script=brute -oN "${line}_brute.NSE"
	echo
}

function ADVSCAN() {
	tput setaf 2 ; echo "[::] Running Discovery NSE scripts on $line" ; tput sgr0
	nmap "$line" -p- -sV --script=discovery -T5 -oA "$line".fullTCP
	echo
}

#2. Weak Credentials 
#2.1 Look for weak passwords used in the network for login services. 
 #2.1.1 Have a built-in password.lst to check for weak passwords.
function GEN_CREDS() {
echo "1
1234
password
password1
Passw0rd!
1234567aA
admin
12345678
kali
user
msfadmin" > PASS.lst

# creating built-in username list
echo "administrator
Admin
admin
kali
user
msfadmin
alice
bob
charlie" > USR.lst
}

#2.1.2 Allow the user to supply their own password list.

# defining a function to receive user cred lists.

function GET_CREDS()
{
	
	read -p ">>   " INPUT_PATH
	
	INPUT_PATH="${INPUT_PATH/#\~/$HOME}"
	 
	cp "$INPUT_PATH" "$DIRC"/ || {
		tput setaf 1 ; echo "[!] Failed to find your file. Exiting." ; tput sgr0
		exit
	}
	
	USER_CRED_FILE="$(basename "$INPUT_PATH")"

}

# Prompting user to choose builtin or their own cred lists
function CRED_CHOICE() {
echo
read -p "$(tput bold)[-] Please choose credential lists or use default lists.$(tput sgr0)

1) I'll use my own.

2) Default lists would do.

>>   " CRED_Choice

case "$CRED_Choice" in
1)
	echo
	echo "[+] Please enter the path of your password list"
	cd "$START_DIR"
	GET_CREDS
	cd "$DIRC"
	mv "$USER_CRED_FILE" PASS.lst
	sleep 1
	echo
	echo "[+] Please enter the path of your username list"
	cd "$START_DIR"
	GET_CREDS
	cd "$DIRC"
	mv "$USER_CRED_FILE" USR.lst
	echo
	sleep 1
	;;
2)
	echo
	echo "[+] Using default lists..."
	echo
	GEN_CREDS
	sleep 1
	;;
*)
	echo "[!] Invalid choice. Exiting."
	exit
	;;
esac
}

case "$MODE" in 
 
#1.3.1 Basic: scans the network for TCP and UDP, including the service version and weak passwords. 
1) 
	
	tput setaf 2 ; echo "[::] A basic scan was chosen on $NETWORK." ; tput sgr0
	sleep 1
	echo
	
	CRED_CHOICE
	sleep 2
	
	tput setaf 2 ; echo "[::] Initiating scan... This could take a while..." ; tput sgr0
	
	HD
	
	while read -r line; do
		SCAN
	done < up_hosts.lst
		
	;;
	
#1.3.2 Full: include Nmap Scripting Engine (NSE), weak passwords, and vulnerability analysis. 
2)
	# Since a full scan was chosen a special variable is created, set to 1 to be used later.
	FULL=1
	
	tput setaf 2 ; echo "[::] A full scan was chosen on $NETWORK." ; tput sgr0
	sleep 1
	echo
	
	CRED_CHOICE
	
	tput setaf 2 ; echo "[::] Initiating scan... This could take a while..." ; tput sgr0
	
	HD
	
	while read -r line; do
		SCAN
		ADVSCAN
	done < up_hosts.lst
	
	;;

#1.4 Make sure the input is valid. 
*)
	tput setaf 1 ; echo "[!] Invalid choice. Exiting..." ; tput sgr0
	exit
	;;
esac


#2.2 Login services to check include: SSH, RDP, FTP, and TELNET. 

function HYDRA() {
	for S in ssh rdp ftp telnet ; do
		if ls *.gnmap >/dev/null 2>&1; then
			grep "$S" *.gnmap | awk '{print $2}' | sort -u > "M_${S}.lst"
		fi
	
	# In case a service target list is empty, this tells hydra to keep going 
	[[ -s "M_${S}.lst" ]] || continue
	
	hydra -L "USR.lst" -P "PASS.lst" -M "M_${S}.lst" "$S" -K -o "hydra_${S}_results.txt"
	done
}
tput setaf 2 ; echo "[::] Checking weak credentials on services with Hydra..." ; tput sgr0
echo
HYDRA


#3. Mapping Vulnerabilities 
 #3.1 Mapping vulnerabilities should only take place if Full was chosen. 
 if [[ "$FULL" == "1" ]] ; then
 
 #3.2 Display potential vulnerabilities via NSE and Searchsploit. 
	echo
	tput setaf 2 ; echo "[::] Finding vulnerabilities..." ; tput sgr0
	echo
	while read -r IP ; do
		nmap "$IP" -sV --script=vuln -oX "${IP}_vulnerabilities.xml"
		
		searchsploit --nmap "${IP}_vulnerabilities.xml" >> SEARCHPLOIT.results
	done < up_hosts.lst
	
else
	:
 fi
#4. Log Results 
 #4.1 During each stage, display the stage in the terminal. 
 #4.2 At the end, show the user the found information. 

echo "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

$(figlet "   Vulner log")

Results log for $NETWORK - $(date)

~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~


Active hosts on the network:" > results.log

cat up_hosts.lst >> results.log

echo "=============================
Scan results per active host
============================= " >> results.log

if ls *.gnmap >/dev/null 2>&1 ; then
	cat *.gnmap >> results.log
fi
echo
echo "=============================
Weak credentials per service
============================= " >> results.log
echo
if ls hydra_*_results.txt >/dev/null 2>&1 ; then
	grep -h "login" hydra_*_results.txt >> results.log
fi

echo
echo "================================
Weak credentials found by Nmap
================================ " >> results.log
echo
if ls *_brute.NSE >/dev/null 2>&1 ; then
	grep -h "Valid credentials" *_brute.NSE >> results.log
fi

echo
if [[ -f SEARCHPLOIT.results ]] ; then
	echo "=================
Vulnerabilities
=================" >> results.log
	cat SEARCHPLOIT.results >> results.log
fi
echo '--------------------------------------------------------------------'
echo
echo "Further details can be found in the individual logs stored in $DIRC." >> results.log


cat results.log 
echo
echo
 #4.3 Allow the user to search inside the results. 
# declaring a function to search the log file
function SEARCH() {
	while true; do
		echo
		tput bold setaf 4 ; read -p "[-] Enter a term for search or press Q to exit. $(tput sgr0)
>>   " SEARCHTERM

		if [[ "$SEARCHTERM" =~ ^[qQ]$ ]] ; then
			echo "[-] Moving on..." 
			break
		fi
	
		if grep -iq -- "$SEARCHTERM" results.log ; then
			grep --color=always -i -n -C 2 -- "$SEARCHTERM" results.log
		else
		echo "[!] No results were found."
		fi
		
		echo
	done
}

SEARCH

#4.4 Allow to save all results into a Zip file. 

# declaring compression and cleanup functions
function ZIPRESULTS() {
	ZIPFILE="VULNER-logs-$(date '+%Y%m%d-%H%M%S').zip"
	
	tput setaf 5 ; echo "[!] Compressing files..." ; tput sgr0
	
	cd "$START_DIR" || return 1

	if zip -r "$ZIPFILE" "$DIRC" > /dev/null 2>&1 ; then
	echo
	tput setaf 2 ; echo "[*] Files have been successfully compressed!" ; tput sgr0
	return 0
	
	else
		tput setaf 1 ; echo "[!] Failed to compress files! Exiting." ; tput sgr0
		exit 1
	fi
}

function CLEANUP() {
	
	 if [[ -n "$DIRC" && -d "$DIRC" ]]; then
        rm -rf -- "$DIRC"
        
        tput setaf 2 ; echo "[+] Original files deleted."
        tput sgr0
    fi
}

echo
read -p "[-] Would you like to save all results into a zip file? [y/n]
>>   " ZIP_CHOICE

if [[ $ZIP_CHOICE =~ [yY] ]] ; then
	ZIPRESULTS
else
	echo "[*] Your results and logs will remain in your chosen folder uncompressed. Exiting."
	cd "$START_DIR" || return 1
	exit
fi

read -p "[-] Would you like to delete $DIRC ? [y/n]
>>   " CLUP
	
if [[ $CLUP =~ [yY] ]] ; then
	CLEANUP
else
	echo "[*] OK! Leaving everything as is. Exiting."
	exit
fi
