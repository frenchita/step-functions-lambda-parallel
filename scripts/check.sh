#!/usr/bin/env bash
set -euo pipefail
export AWS_PAGER=""

: "${AWS_REGION:?Cargá la configuración con source .env}"
stack_name=step-functions-lambda-demo
workflow_arn=$(aws cloudformation describe-stacks --region "$AWS_REGION" \
    --stack-name "$stack_name" \
    --query 'Stacks[0].Outputs[?OutputKey==`WorkflowArn`].OutputValue | [0]' \
    --output text)

if [[ -z "$workflow_arn" || "$workflow_arn" == None ]]; then
    printf 'No se encontró WorkflowArn en el stack %s\n' "$stack_name" >&2
    exit 1
fi

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

run_case() {
    local mode="$1" expected_status="$2" original_error="${3:-}" expected_count="${4:-}"
    local input execution_arn status result terminal_error failures poll compact
    printf -v input '{"orderId":"demo-1","mode":"%s"}' "$mode"
    execution_arn=$(aws stepfunctions start-execution --region "$AWS_REGION" \
        --state-machine-arn "$workflow_arn" --input "$input" \
        --query executionArn --output text)

    status=RUNNING
    for ((poll = 0; poll < 60; poll++)); do
        status=$(aws stepfunctions describe-execution --region "$AWS_REGION" \
            --execution-arn "$execution_arn" --query status --output text)
        [[ "$status" == RUNNING ]] || break
        sleep 2
    done
    [[ "$status" != RUNNING ]] || fail "La ejecución no terminó dentro del límite de la prueba: $execution_arn"
    [[ "$status" == "$expected_status" ]] || fail "$mode: esperaba $expected_status y llegó $status ($execution_arn)"

    if [[ "$status" == SUCCEEDED ]]; then
        result=$(aws stepfunctions describe-execution --region "$AWS_REGION" \
            --execution-arn "$execution_arn" --query output --output text)
        compact=${result//[[:space:]]/}
        [[ "$compact" == *'"orderId":"demo-1"'* && "$compact" == *'"mode":"ok"'* && \
           "$compact" == *'"checks":[{'* && "$compact" == *'"check":"inventory"'* && \
           "$compact" == *'"available":true'* && "$compact" == *'"check":"shipping"'* && \
           "$compact" == *'"method":"standard"'* ]] || fail "Resultado inesperado: $result"
        printf '%s: %s\n%s\n' "$mode" "$status" "$result"
    else
        terminal_error=$(aws stepfunctions describe-execution --region "$AWS_REGION" \
            --execution-arn "$execution_arn" --query error --output text)
        [[ "$terminal_error" == OrderProcessingFailed ]] || fail "$mode: error terminal inesperado: $terminal_error"
        failures=$(aws stepfunctions get-execution-history --region "$AWS_REGION" \
            --execution-arn "$execution_arn" --output json \
            --query "length(events[?type=='TaskFailed' && taskFailedEventDetails.error=='$original_error'])")
        [[ "$failures" == "$expected_count" ]] || fail "$mode: esperaba $expected_count fallos de $original_error y encontré $failures ($execution_arn)"
        printf '%s: %s (%s), fallos de inventario: %s\n' "$mode" "$status" "$terminal_error" "$failures"
    fi
}

run_case ok SUCCEEDED
run_case invalid FAILED InvalidOrder 1
run_case retry FAILED RetryableInventoryError 3
