#!/usr/bin/env bash

# Script: generate_gene_trait_report.sh
#
# Purpose:
#   Generate a tab-separated report of gene models and their associated
#   trait ontology terms from all YAML files in the studies directories
#   of the Gene Function Registry.
#
# Usage:
#   From the root of the gene-function-registry repository, run:
#
#       ./scripts/generate_gene_trait_report.sh
#
# Requirements:
#   - Bash
#   - Mike Farah's yq (v4; tested with v4.54.3)
#   - Standard command-line utilities, including find, sort, and awk
#
# Output:
#   Stats/gene_trait_report.tsv
#
#   The report contains four tab-separated columns:
#       Filename
#       gene_model_full_id
#       entity_name
#       entity
#
# Report behavior:
#   - Processes both .yml and .yaml files within studies directories.
#   - Processes each document independently in multi-document YAML files.
#   - Generates a separate row for each trait associated with a gene model.
#   - Includes relation_name and relation pairs as separate rows in the
#     entity_name and entity columns, respectively.
#   - Retains missing ontology accessions as null values to facilitate
#     identification of potential registry curation issues.
#   - Processes files in a consistent, alphabetical path order to ensure
#     reproducible output.
#   - Replaces the existing report upon successful completion.
#
# The resulting report can be used to summarize gene-trait associations,
# evaluate ontology term usage, and identify potential annotation or
# formatting inconsistencies within the Gene Function Registry.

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
