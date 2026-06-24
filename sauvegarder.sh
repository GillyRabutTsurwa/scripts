#!/bin/bash

SOURCE="$1";
DESTINATION="$2";
CURRENT_DATE=$(date +%d-%m-%Y);
# in the two lines below, i'm using parametre expansion; very nice & powerful
REMOTE_HOST="${DESTINATION%:*}";
REMOTE_DIR_PATH=${DESTINATION##*:};
RUN_COMMAND=$(which rsync);

if [ $# -lt 2 ]
then
  echo "Usage: backup.sh <source_directory> <target_directory> <test_option: test>";
  echo "This script needs at least 2 arguements";
  exit 1;
fi
command -v rsync &> /dev/null || echo "You need to install rsync to run this script";
test -d "$SOURCE/logs" || { mkdir -p "$SOURCE/logs" && touch "$SOURCE/logs/backup_$CURRENT_DATE.log"; }
if [[ "$DESTINATION" == *":"* ]]
then
  ssh "$REMOTE_HOST" <<"EOF"
    test -d "$DESTINATION" || mkdir -p "$REMOTE_DIR_PATH";
EOF
  RSYNC_OPTIONS=(--archive --verbose --delete --backup --backup-dir=$REMOTE_DIR_PATH/backup/$CURRENT_DATE --exclude=logs);
else
  echo "Attempting to make directory";
  test -d "$DESTINATION" || mkdir -p "$DESTINATION";
  RSYNC_OPTIONS=(--archive --verbose --delete --backup --backup-dir=$2/backup/$CURRENT_DATE --exclude=logs);
fi
echo "Creating excludes list file if it doesn't exist";
test -f /tmp/sauvegarder_excludes.txt || touch /tmp/sauvegarder_excludes.txt;
echo "Finding node_modules directories...";
echo "node_modules" 1> /tmp/sauvegarder_excludes.txt;
echo "Ignoring the node_modules directories";
RSYNC_OPTIONS+=(--exclude-from=/tmp/sauvegarder_excludes.txt);
test "$3" = "--test" && RSYNC_OPTIONS+=(--dry-run);
echo "${RSYNC_OPTIONS[@]}";
$RUN_COMMAND "$SOURCE" "$DESTINATION" "${RSYNC_OPTIONS[@]}" >>"$SOURCE/logs/backup_$CURRENT_DATE.log";
truncate -s 0 /tmp/sauvegarder_excludes.txt;

# Attention
# ce code ci-dessous:
# ./backup.sh text-files backup
# ne fonctionne pas pareillement que celui-ci:
# ./backup.sh text-files/ backup
# le premier code va copier le dossier "text-files" et tout ses contenants dans notre dossier backup
# alors que le deuxieme va copier seulement le contentants du dossier "text-files". Le dossier lui-meme ne sera pas transfere
# utiliser l'un ou l'autre selon vos besoins

# merci Yahuah, mon Seigneur
# may you sanctify this piece of code, and may it glorify you
