#!/usr/bin/env bash

#
# search_gene_symbols.sh
#
# Purpose:
#   Search Gene Function Registry study YAML files for one or
#   more gene symbol patterns across all genera and species.
#
# Requirements:
#   Bash and Mike Farah's yq (version 4).
#
# Usage:
#   Run from the root of the Gene Function Registry repository.
#
#   bash scripts/search_gene_symbols.sh PATTERN [PATTERN ...]
#
# Examples:
#   Single gene symbol pattern:
#     bash scripts/search_gene_symbols.sh PGIP
#
#   Multiple gene symbol patterns:
#     bash scripts/search_gene_symbols.sh FT MFT TFL
#
#   Exact gene symbol:
#     bash scripts/search_gene_symbols.sh '^GmFT5a$'
#
#   Case-insensitive search:
#     bash scripts/search_gene_symbols.sh '(?i)PGIP'
#
#   Save results to a TSV file:
#     bash scripts/search_gene_symbols.sh FT MFT TFL > results.tsv
#
# Search behavior:
#   - Searches only the gene_symbols field.
#   - Uses case-sensitive regular expressions by default.
#   - Supports partial and exact gene symbol matching.
#   - Combines multiple search patterns using logical OR.
#   - Supports YAML files containing multiple documents.
#   - Extracts DOIs only from documents with matching symbols.
#   - Removes duplicate matching symbols and DOIs within each file.
#
# Output:
#   Tab-separated results with one row per matching YAML file.
#
#   Columns:
#     Filename
#     Matching_gene_symbols
#     DOIs
#
#   Multiple values within a column are separated by semicolons.
#   If no matches are found, only the column headers are returned.
#
#   This script does not modify any YAML files.
#

set -euo pipefail

# Check that at least one search pattern was provided
if [[ $# -eq 0 ]]; then
    echo "Usage: $0 PATTERN [PATTERN ...]" >&2
    exit 1
fi

# Check that yq is installed
if ! command -v yq >/dev/null 2>&1; then
    echo "Error: yq is not installed." >&2
    exit 1
fi

# Combine the supplied patterns using regex OR
PATTERN=$(IFS='|'; echo "$*")
export PATTERN

# Identify YAML files within species studies directories
shopt -s nullglob

files=(./*/*/studies/*.yml ./*/*/studies/*.yaml)

# Check that YAML files were found
if [[ ${#files[@]} -eq 0 ]]; then
    echo "Error: No study YAML files found." >&2
    exit 1
fi

# Print output header
printf "Filename\tMatching_gene_symbols\tDOIs\n"

# Search each YAML file
for file in "${files[@]}"; do

    matches=$(yq eval-all -r '
        [
            .gene_symbols[] |
            select(test(strenv(PATTERN)))
        ] | unique | join("; ")
    ' "$file")

    # Skip files without matching gene symbols
    if [[ -z "$matches" ]]; then
        continue
    fi

   # Extract unique DOIs from documents with matching gene symbols
    # Extract unique DOIs from documents with matching gene symbols
    dois=$(yq eval-all -r '
        [
            select(.gene_symbols[] | test(strenv(PATTERN))) |
            .references[].doi |
            select(. != null and . != "")
        ] | unique | join("; ")
    ' "$file")

    # Retain records without DOIs
    if [[ -z "$dois" ]]; then
        dois="NA"
    fi

    # Print one row per matching file
    printf "%s\t%s\t%s\n" \
        "$(basename "$file")" \
        "$matches" \
        "$dois"

done

