#!/bin/bash
set -o pipefail

# Usage: ./scripts/run-unused-images-cleanup.sh <SITE_ID> [--delete]
# NOTE: for the wp commands, i'm adding the ssh flag so i can connect to the wordpress site running in my docker container
# therefore, each wp command will have "--ssh=..."
# as a result, i doubt i need to use BASE_DIR

# 1. Setup variables
SITE_ID=${1:-1}
DELETE_MODE=false
TEMPLATE_FILE="$HOME/.templates/find_unused_images.sql.template"
TEMP_SQL="$HOME/.databases/temp_query_${SITE_ID}.sql"
SITE_URL="$(terminus wp su-edu.test -- site list --fields=blog_id,url --format=csv | awk -F, -v site_id="$SITE_ID" '$1 == site_id {print $2}')"

echo "Printing information for: $SITE_URL"
# 1.5 Setup conditional variables
if [ "$2" == "--delete" ]; then
	DELETE_MODE=true
fi
if [ "$SITE_ID" -eq 1 ]; then
	export DB_PREFIX="zbazzsu25_"
	export LIMIT_CLAUSE="LIMIT 250;"
else
	export DB_PREFIX="zbazzsu25_${SITE_ID}_"
	export LIMIT_CLAUSE=""
fi

function verify_dependencies() {
	# 2. Verify dependencie$s
	if ! command -v envsubst &> /dev/null; then
		echo "Error: envsubst is not installed. Please install gettext."
		exit 1
	fi
	if ! command -v wp &> /dev/null; then
		echo "Error: wp-cli (wp) is not installed or not in your PATH."
		exit 1
	fi
}

function generate_sql_file() {
	# 3. Generate the SQL file
	echo "Generating SQL for Site ID: $SITE_ID (Prefix: $DB_PREFIX)..."
	if [ ! -f "$TEMPLATE_FILE" ]; then
		echo "Error: Template file not found at $TEMPLATE_FILE"
		exit 1
	fi
	envsubst < "$TEMPLATE_FILE" > "$TEMP_SQL"
	SQL_QUERY=$(cat "$TEMP_SQL")
	# 4. Execution
	if [ "$DELETE_MODE" = true ]; then
		echo "⚠️  WARNING: DELETION MODE ENABLED ⚠️"
		echo "This will permanently delete all unused images for Site $SITE_ID."
		read -p "Are you absolutely sure? (y/n) " -n 1 -r
		echo
		if [[ ! $REPLY =~ ^[Yy]$ ]]; then
			echo "Deletion aborted."
			rm -f "$TEMP_SQL"
			exit 1
		fi
		echo "Executing deletion..."
		local errors=0
		local success_count=0
		local total_count=0
		# We read IDs one-by-one from the query to catch individual failures
		# The process substitution < <(...) allows us to pipe into a while loop
		while read -r ID; do
			# Skip empty lines or whitespace avec parametre expansion
			[[ -z "${ID// /}" ]] && continue
			# Ensure the ID is purely numeric
			if [[ "$ID" =~ ^[0-9]+$ ]]; then
				((total_count++))
				# Attempt deletion. Redirect output to keep terminal clean,
				# but we catch the exit status.
				# NOTE: don't need to define the path like --path="$WP_PATH" because i'm now using the --ssh flag
				# the < /dev/null in the command below forces the command to strictly follow the Arguments you provided...
				# ... and prevents it from accidentally interacting with the Stream that is feeding the loop
				if terminus wp su-edu.test -- post delete "$ID" --force --url="$SITE_URL" < /dev/null > /dev/null 2>&1; then
					echo "✅ Success deleting ID: $ID"
					((success_count++))
				else
					echo "❌ Failed to delete ID: $ID"
					((errors++))
				fi
			fi
			# NOTE: don't need to define the path like --path="$WP_PATH" because i'm now using the --ssh flag
		done < <(terminus wp su-edu.test -- db query --skip-column-names --url="$SITE_URL" --execute="$SQL_QUERY")
		if [ $total_count -eq 0 ]; then
			echo "ℹ️  No unused images were found to clean up."
		elif [ $errors -eq 0 ]; then
			echo "✅ Cleanup complete. Deleted $success_count of $total_count images."
		else
			echo "⚠️  Cleanup finished with issues. $success_count succeeded, $errors failed."
		fi
	else
		echo "Running Dry Run (listing IDs)..."
		# In dry run, we just want to see the list
		# NOTE: don't need to define the path like --path="$WP_PATH" because i'm now using the --ssh flag
		if terminus wp su-edu.test -- db query --skip-column-names --url="$SITE_URL" --execute="$SQL_QUERY"; then
			echo "---------------------------------------------------"
			echo "Dry run complete. To delete, run: $0 $SITE_ID --delete"
		else
			echo "Dry run failed. Check your DB connection or Prefix."
		fi
	fi
}

function cleanup() {
	# 5. Cleanup
	rm -f "$TEMP_SQL"
	echo "Deleted temp SQL file"
}

# Main execution flow
verify_dependencies
generate_sql_file
cleanup
