#!/bin/bash

SOURCE="$1";
DESTINATION="$2";
TEST_OPTION="$3"; # find better name for this variable
CURRENT_DATE=$(date +%d-%m-%Y);
REMOTE_HOST="${DESTINATION%:*}";
REMOTE_DIR_PATH=${DESTINATION##*:};
RSYNC_OPTIONS=(--archive --verbose --delete --backup --exclude=logs);
RUN_COMMAND=$(which rsync);


function script_exec_check () {
  if [ $# -lt 2 ]
  then
    echo "Usage: backup.sh <source_directory> <target_directory> <test_option: test>";
    echo "This script needs at least 2 arguements";
    exit 1;
  fi
}

function verify_command () {
  command -v rsync &> /dev/null || echo "You need to install rsync to run this script";
}

function create_logs() {
  test -d "$SOURCE/logs" || { mkdir -p "$SOURCE/logs" && touch "$SOURCE/logs/backup_$CURRENT_DATE.log"; }
  if [[ "$DESTINATION" == *":"* ]]
  then
    ssh "$REMOTE_HOST" "test -d '$REMOTE_DIR_PATH' || mkdir -p '$REMOTE_DIR_PATH'";
    # for some reason "$HOME does not work when transfering to remote due to permissons"
    # although this is not ideal, the ~ that signifies the same thing works well
    # therefore i'm using this if clause to differentiate between the two
    # it's not too bad. we move
    RSYNC_OPTIONS+=(--backup-dir=~/.backups/$CURRENT_DATE);
  else
    test -d "$REMOTE_DIR_PATH" || mkdir -p "$REMOTE_DIR_PATH";
    RSYNC_OPTIONS+=(--backup-dir=$HOME/.backups/$CURRENT_DATE);
  fi
}

function prep_excludes_file() {
  echo "Creating excludes list file if it doesn't exist";
  test -f /tmp/sauvegarder_excludes.txt || touch /tmp/sauvegarder_excludes.txt;
  echo "Finding node_modules directories...";
  echo "node_modules" 1> /tmp/sauvegarder_excludes.txt;
  echo "Ignoring the node_modules directories";
  RSYNC_OPTIONS+=(--exclude-from=/tmp/sauvegarder_excludes.txt);
}

function run_command() {
  test "$TEST_OPTION" = "--test" && RSYNC_OPTIONS+=(--dry-run);
  echo "${RSYNC_OPTIONS[@]}";
  $RUN_COMMAND "$SOURCE" "$DESTINATION" "${RSYNC_OPTIONS[@]}" >>"$SOURCE/logs/backup_$CURRENT_DATE.log";
}

function nettoyage() {
  truncate -s 0 /tmp/sauvegarder_excludes.txt;
}

script_exec_check $SOURCE $DESTINATION;
verify_command;
create_logs;
prep_excludes_file;
run_command;
nettoyage;

# Attention
# ce code ci-dessous:
# ./backup.sh text-files backup
# ne fonctionne pas pareillement que celui-ci:
# ./backup.sh text-files/ backup
# le premier code va copier le dossier "text-files" et tout ses contenants dans notre dossier backup
# alors que le deuxieme va copier seulement le contentants du dossier "text-files". Le dossier lui-meme ne sera pas transfere
# utiliser l'un ou l'autre selon vos besoins

# merci Yahuah, mon Seigneur
# may You sanctify this piece of code, and may it glorify You
