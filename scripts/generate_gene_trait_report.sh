#!/usr/bin/env bash

set -euo pipefail

# Determine the repository root relative to this script
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Define output directory and file
OUTPUT_DIR="${REPO_ROOT}/Stats"
OUTPUT_FILE="${OUTPUT_DIR}/gene_trait_report.tsv"

# Check that yq is installed
if ! command -v yq >/dev/null 2>&1; then
    echo "Error: yq is not installed." >&2
    exit 1
fi

# Create the output directory if necessary
mkdir -p "$OUTPUT_DIR"

# Create a temporary output file
TEMP_FILE="$(mktemp "${OUTPUT_DIR}/.gene_trait_report.XXXXXX")"
trap 'rm -f "$TEMP_FILE"' EXIT

# Write the TSV header
printf 'Filename\tgene_model_full_id\tentity_name\tentity\n' > "$TEMP_FILE"

# Find all YAML files within studies directories
while IFS= read -r -d '' yaml_file; do

    export YAML_FILENAME="$(basename "$yaml_file")"

    # Extract gene model and associated trait and relation pairs
    yq eval -r -N '
        .gene_model_full_id as $gene |
        .traits[] |
        (
            (
                select(has("entity_name")) |
                [
                    strenv(YAML_FILENAME),
                    $gene,
                    .entity_name,
                    .entity
                ]
            ),
            (
                select(has("relation_name")) |
                [
                    strenv(YAML_FILENAME),
                    $gene,
                    .relation_name,
                    .relation
                ]
            )
        ) |
        @tsv
    ' "$yaml_file" | awk 'NF > 0' >> "$TEMP_FILE"

done < <(
    find "$REPO_ROOT" -type f \
        -path '*/studies/*' \
        \( -name '*.yml' -o -name '*.yaml' \) \
        -print0 | LC_ALL=C sort -z
)

# Replace the previous report after successful extraction
mv "$TEMP_FILE" "$OUTPUT_FILE"

# Report completion
echo "Gene trait report generated successfully."
echo "Output: $OUTPUT_FILE"
echo "Total records: $(awk 'END {print NR-1}' "$OUTPUT_FILE")"