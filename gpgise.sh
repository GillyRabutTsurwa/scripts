#!/bin/bash
# # Encrypts or decrypts a file using GPG, replacing the original file securely

MODE="$1";
FILE="$2";

set -euo pipefail; # qu'est-ce que ca fait ?

function usage() {
  echo "Usage";
  echo " $0 encrypt <file>";
  echo " $0 decrypt <file>";
  exit 1;
}

function fail {
    printf '%s\n' "$1" 1>&2 ## Send message to stderr.
    exit "${2-1}" ## Return a code specified by $2, or 1 by default.
}

function verify_command_tools() {
  command_tool="$1";
  if ! command -v "$command_tool" &> /dev/null
  then
    echo "Error: $command_tool is not installed";
    exit 1;
  fi
}

function encrypt_file() {
  [[ -f "$FILE" ]] || fail "Error: $FILE does not exist or is not a file" 3;

	echo "[*] Encrypting $FILE...";
  gpg --symmetric --no-symkey-cache "$FILE";
  echo "[*] Securely deleting original...";
  shred --remove "$FILE";
  echo "[+] Done. Encrypted file: $FILE.gpg";
}

function decrypt_file() {
  ENCRYPTED_FILE="$FILE"; # pas nécessaire, mais rend le code plus lisible
  [[ "$ENCRYPTED_FILE" == *.gpg ]] || fail "Error: $ENCRYPTED_FILE does not exist or cannot be decrypted" 2;

  echo "[*] Decrypting $ENCRYPTED_FILE...";
  gpg --output "${ENCRYPTED_FILE%.gpg}" --decrypt "$ENCRYPTED_FILE"; # "${ENCRYPTED_FILE%.gpg}" retire le ".gpg" de la chaîne
  echo "[*] Securely deleting encrypted file...";
  shred --remove "$ENCRYPTED_FILE";
  echo "[+] Done. Decrypted file: $ENCRYPTED_FILE";
}

verify_command_tools "gpg";
verify_command_tools "shred";

[[ $# -eq 2 ]] || usage;

case "$MODE" in
  "encrypt")
    encrypt_file;
    ;;
  "decrypt")
    decrypt_file;
    ;;
  *)
    usage;
    ;;
esac
